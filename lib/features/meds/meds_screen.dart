import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/db/repository.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';

/// Bir günlük planlanmış doz.
class DoseItem {
  DoseItem(this.med, this.at, this.status);
  final Medication med;
  final DateTime at;
  String? status;

  static Future<List<DoseItem>> forDay(HealthRepository repo, DateTime day) async {
    final meds = await repo.medications(activeOnly: true);
    final logs = await repo.medLogs(day: day);
    final out = <DoseItem>[];
    final d0 = DateTime(day.year, day.month, day.day);
    for (final m in meds) {
      if (m.startDate != null && DateTime(m.startDate!.year, m.startDate!.month, m.startDate!.day).isAfter(d0)) continue;
      if (m.endDate != null && DateTime(m.endDate!.year, m.endDate!.month, m.endDate!.day).isBefore(d0)) continue;
      for (final tm in m.times) {
        final p = TrFormat.parseTime(tm);
        if (p == null) continue;
        final at = DateTime(day.year, day.month, day.day, p.h, p.m);
        final log = logs.where((l) => l.medId == m.id && l.scheduledAt == at).toList();
        out.add(DoseItem(m, at, log.isEmpty ? null : log.first.status));
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }
}

class DoseTile extends StatelessWidget {
  const DoseTile({super.key, required this.dose, required this.onChanged});
  final DoseItem dose;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final late = dose.status == null && dose.at.isBefore(now.subtract(const Duration(minutes: 30)));
    final color = switch (dose.status) { 'alindi' => AppColors.success, 'atlandi' => Colors.grey, _ => late ? AppColors.warning : AppColors.turquoise };
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(dose.status == 'alindi' ? Icons.check_rounded : dose.status == 'atlandi' ? Icons.remove_rounded : Icons.medication_rounded, color: color),
      ),
      title: Text(dose.med.name, style: TextStyle(fontWeight: FontWeight.w700, decoration: dose.status == 'alindi' ? TextDecoration.lineThrough : null)),
      subtitle: Text('${TrFormat.time(dose.at)} • ${dose.med.doseText ?? 'Planlanan doz'}${late ? ' • zamanı geçti' : ''}${dose.status == 'atlandi' ? ' • atlandı' : ''}'),
      trailing: dose.status == null
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Atlandı',
                icon: const Icon(Icons.close_rounded),
                onPressed: () async {
                  await context.repo.logDose(dose.med.id!, dose.at, 'atlandi');
                  await onChanged();
                },
              ),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: () async {
                  await context.repo.logDose(dose.med.id!, dose.at, 'alindi');
                  await onChanged();
                },
                child: const Text('Aldım'),
              ),
            ])
          : TextButton(
              onPressed: () async {
                await context.repo.undoDose(dose.med.id!, dose.at);
                await onChanged();
              },
              child: const Text('Geri al'),
            ),
    );
  }
}

/// Alerji ile olası eşleşmeler (ad/etken madde ve bilinen ilaç sınıfları).
class AllergyChecker {
  static const classes = <String, List<String>>{
    'penisilin': ['penisilin', 'amoksisilin', 'ampisilin', 'piperasilin', 'benzatin', 'sultamisilin', 'amoxicillin', 'ampicillin'],
    'nsaii': ['aspirin', 'asetilsalisilik', 'ibuprofen', 'naproksen', 'diklofenak', 'deksketoprofen', 'ketoprofen', 'flurbiprofen', 'etodolak', 'meloksikam', 'indometazin', 'naproxen', 'diclofenac'],
    'sulfonamid': ['sulfametoksazol', 'sülfametoksazol', 'sulfasalazin', 'trimetoprim-sulfametoksazol', 'sulfamethoxazole'],
  };

  static List<String> check(Medication m, List<Condition> allergies) {
    final hay = TrFormat.fold('${m.name} ${m.activeIngredient ?? ''}');
    final out = <String>[];
    for (final a in allergies) {
      final an = TrFormat.fold(a.name);
      if (an.length >= 3 && (hay.contains(an) || an.contains(TrFormat.fold(m.name)))) {
        out.add(a.name);
        continue;
      }
      for (final e in classes.entries) {
        final keyHit = an.contains(e.key) || (e.key == 'nsaii' && (an.contains('aspirin') || an.contains('nsai'))) || (e.key == 'sulfonamid' && an.contains('sulf'));
        if (keyHit && e.value.any((x) => hay.contains(TrFormat.fold(x)))) {
          out.add(a.name);
          break;
        }
      }
    }
    return out;
  }
}

class MedsScreen extends StatefulWidget {
  const MedsScreen({super.key});
  @override
  State<MedsScreen> createState() => _MedsScreenState();
}

class _MedsScreenState extends State<MedsScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this);
  List<DoseItem> _doses = [];
  List<Medication> _meds = [];
  List<Condition> _allergies = [];
  Map<DateTime, (int, int)> _adherence = {};
  int _v = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = context.watch<AppState>().dataVersion;
    if (v != _v) {
      _v = v;
      _load();
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.repo;
    final doses = await DoseItem.forDay(repo, DateTime.now());
    final meds = await repo.medications();
    final allergies = await repo.conditions('alerji');
    final adh = <DateTime, (int, int)>{};
    final now = DateTime.now();
    for (var i = 13; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
      final ds = await DoseItem.forDay(repo, d);
      adh[d] = (ds.where((x) => x.status == 'alindi').length, ds.length);
    }
    if (mounted) {
      setState(() {
      _doses = doses;
      _meds = meds;
      _allergies = allergies;
      _adherence = adh;
    });
    }
  }

  Future<void> _changed() async {
    await _load();
    if (mounted) context.read<AppState>().touch();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'İlaç ve Tedavi Merkezi',
      subtitle: 'Advanced Pharma System',
      icon: Icons.medication_rounded,
      color: CategoryColors.treatment,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, isScrollable: true, tabAlignment: TabAlignment.start, tabs: const [
        Tab(text: 'Bugün'),
        Tab(text: 'İlaçlarım'),
        Tab(text: 'Uyum ve geçmiş'),
        Tab(text: 'Bilgi ve etkileşim'),
      ]),
      fab: FloatingActionButton.extended(onPressed: () => _edit(null), icon: const Icon(Icons.add_rounded), label: const Text('İlaç ekle')),
      body: TabBarView(controller: _tabs, children: [_today(), _list(), _history(), MedInfoTab(meds: _meds)]),
    );
  }

  Widget _today() {
    final taken = _doses.where((d) => d.status == 'alindi').length;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      AppCard(
        child: Row(children: [
          RingProgress(value: _doses.isEmpty ? 0 : taken / _doses.length, center: Text('$taken/${_doses.length}', style: const TextStyle(fontWeight: FontWeight.w800))),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Bugünkü dozlar', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(_doses.isEmpty ? 'Saat tanımlı aktif ilacınız yok.' : 'Aldığınız dozları işaretleyin. Stok otomatik düşer.'),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      const InfoBanner('Uygulama ilaç başlatma, bırakma veya doz değiştirme önerisi vermez. Doz soruları için hekiminize veya eczacınıza danışın.', kind: BannerKind.info),
      const SizedBox(height: 8),
      if (_doses.isNotEmpty) AppCard(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: [for (final d in _doses) DoseTile(dose: d, onChanged: _changed)])),
      if (_doses.isEmpty) EmptyState(icon: Icons.alarm_add_rounded, title: 'Planlı doz yok', message: 'İlaç ekleyip kullanım saatlerini girin; hatırlatmalar otomatik kurulur.', action: 'İlaç ekle', onAction: () => _edit(null)),
    ]);
  }

  Widget _list() {
    if (_meds.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyState(icon: Icons.medication_outlined, title: 'Kayıtlı ilaç yok', message: 'İlaçlarınızı elle ekleyebilir veya reçete fotoğrafından okutabilirsiniz.', action: 'İlaç ekle', onAction: () => _edit(null)),
        OutlinedButton.icon(onPressed: _scanPrescription, icon: const Icon(Icons.document_scanner_rounded), label: const Text('Reçete fotoğrafı / PDF analiz et')),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      OutlinedButton.icon(onPressed: _scanPrescription, icon: const Icon(Icons.document_scanner_rounded), label: const Text('Reçete fotoğrafı / PDF analiz et')),
      const SizedBox(height: 12),
      for (final m in _meds) ...[
        _medCard(m),
        const SizedBox(height: 10),
      ],
    ]);
  }

  Widget _medCard(Medication m) {
    final t = Theme.of(context);
    final hits = AllergyChecker.check(m, _allergies);
    return AppCard(
      onTap: () => _edit(m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: (m.active ? AppColors.info : Colors.grey).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.medication_rounded, color: m.active ? AppColors.info : Colors.grey),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text([if (m.activeIngredient != null) m.activeIngredient!, if (m.strength != null) m.strength!, if (m.form != null) m.form!].join(' • '), style: t.textTheme.bodySmall),
            ]),
          ),
          if (!m.active) const StatusChip('Pasif', color: Colors.grey),
          if (m.isLowStock) const StatusChip('Stok az', color: AppColors.warning, icon: Icons.inventory_2_rounded),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (m.doseText != null) Chip(avatar: const Icon(Icons.straighten_rounded, size: 16), label: Text(m.doseText!)),
          for (final tm in m.times) Chip(avatar: const Icon(Icons.alarm_rounded, size: 16), label: Text(tm)),
          if (m.stockCount != null) Chip(avatar: const Icon(Icons.inventory_2_rounded, size: 16), label: Text('${TrFormat.num(m.stockCount, decimals: 0)} ${m.stockUnit ?? 'adet'} kaldı')),
          if (m.endDate != null) Chip(avatar: const Icon(Icons.event_rounded, size: 16), label: Text('Bitiş: ${TrFormat.date(m.endDate)}')),
        ]),
        if (m.instructions != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(m.instructions!, style: t.textTheme.bodySmall)),
        if (hits.isNotEmpty) ...[
          const SizedBox(height: 8),
          InfoBanner('Alerji listenizle olası eşleşme: ${hits.join(', ')}. Bu ilacı kullanmadan önce hekiminize veya eczacınıza danışın.', kind: BannerKind.danger, title: 'Alerji uyarısı'),
        ],
      ]),
    );
  }

  Widget _history() {
    final days = _adherence.keys.toList();
    final total = _adherence.values.fold<int>(0, (a, b) => a + b.$2), taken = _adherence.values.fold<int>(0, (a, b) => a + b.$1);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Son 14 gün tedavi uyumu', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(total == 0 ? 'Planlı doz bulunmuyor.' : '$total planlı dozun $taken tanesi alındı olarak işaretlendi (%${(taken * 100 / total).round()}).'),
          const SizedBox(height: 12),
          DailyBarChart(days: days, values: [for (final d in days) _adherence[d]!.$2 == 0 ? 0 : _adherence[d]!.$1 * 100 / _adherence[d]!.$2], unit: '%', color: AppColors.success),
        ]),
      ),
      const SectionTitle('Tedavi geçmişi'),
      for (final m in _meds)
        AppCard(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(m.active ? Icons.play_circle_fill_rounded : Icons.stop_circle_rounded, color: m.active ? AppColors.success : Colors.grey),
            const SizedBox(width: 10),
            Expanded(child: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('${TrFormat.date(m.startDate)} → ${m.endDate == null ? (m.active ? 'devam' : '—') : TrFormat.date(m.endDate)}'),
          ]),
        ),
    ]);
  }

  Future<void> _edit(Medication? m) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => MedEditScreen(med: m)));
    if (saved == true) await _changed();
  }

  Future<void> _scanPrescription() async {
    if (!await ensureAiConsent(context)) return;
    final s = context.services;
    PickedFile? f;
    try {
      f = await s.files.pickDocument();
    } on FileTooLarge catch (e) {
      toast(context, e.toString(), error: true);
      return;
    }
    if (f == null || !mounted) return;
    final bytes = f.isImage ? FileService.downscaleForAi(f.bytes) : f.bytes;
    showDialog(context: context, barrierDismissible: false, builder: (_) => const AlertDialog(content: BusyOverlay(message: 'Reçete okunuyor…')));
    try {
      final j = await s.healthAi.askJson(
        'Bu reçete/ilaç belgesindeki ilaçları OKUNDUĞU GİBİ çıkar. Okuyamadığın alanları null bırak, ASLA tahmin etme. '
        'Doz önerisi yapma; yalnızca belgede yazanı aktar. Biçim: {"medications":[{"name":"","active_ingredient":null,"strength":null,"form":null,"dose_text":null,"instructions":null}],"unreadable_notes":""}',
        attachments: [AiAttachment(mime: f.isImage ? 'image/jpeg' : f.mime, bytes: bytes)],
        includeHistory: false,
        task: 'prescription',
      );
      if (!mounted) return;
      Navigator.pop(context);
      final list = (j['medications'] as List? ?? []).whereType<Map>().toList();
      if (list.isEmpty) {
        toast(context, 'Belgede okunabilir ilaç bulunamadı. Elle ekleyebilirsiniz.', error: true);
        return;
      }
      final selected = await showDialog<List<Map>>(context: context, builder: (_) => _PrescriptionReview(items: list, note: j['unreadable_notes'] as String?));
      if (selected == null) return;
      for (final it in selected) {
        await s.repo.saveMedication(Medication(
          name: (it['name'] as String?)?.trim().isNotEmpty == true ? it['name'] as String : 'Adı okunamadı',
          activeIngredient: it['active_ingredient'] as String?,
          strength: it['strength'] as String?,
          form: it['form'] as String?,
          doseText: it['dose_text'] as String?,
          instructions: it['instructions'] as String?,
          startDate: DateTime.now(),
          reminders: false,
          notes: 'Reçeteden AI ile aktarıldı — saatleri ve bilgileri kontrol edin.',
        ));
      }
      await s.repo.saveDocument(HealthDocument(title: 'Reçete ${TrFormat.date(DateTime.now())}', category: 'Reçete', docDate: DateTime.now(), filePath: f.path, mime: f.mime));
      toast(context, '${selected.length} ilaç eklendi. Kullanım saatlerini düzenlemeyi unutmayın.');
      await _changed();
    } on AiException catch (e) {
      if (mounted) {
        Navigator.pop(context);
        toast(context, e.userMessage, error: true);
      }
    }
  }
}

class _PrescriptionReview extends StatefulWidget {
  const _PrescriptionReview({required this.items, this.note});
  final List<Map> items;
  final String? note;
  @override
  State<_PrescriptionReview> createState() => _PrescriptionReviewState();
}

class _PrescriptionReviewState extends State<_PrescriptionReview> {
  late final _sel = List<bool>.filled(widget.items.length, true);
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Okunan ilaçları kontrol edin'),
      content: SizedBox(
        width: 480,
        child: ListView(shrinkWrap: true, children: [
          const Text('AI okuması hatalı olabilir. Eklemeden önce her bilgiyi reçeteyle karşılaştırın.'),
          for (var i = 0; i < widget.items.length; i++)
            CheckboxListTile(
              value: _sel[i],
              onChanged: (v) => setState(() => _sel[i] = v ?? false),
              title: Text('${widget.items[i]['name'] ?? 'Adı okunamadı'}'),
              subtitle: Text([widget.items[i]['strength'], widget.items[i]['dose_text'], widget.items[i]['instructions']].whereType<String>().join(' • ')),
            ),
          if ((widget.note ?? '').isNotEmpty) InfoBanner('Okunamayan kısımlar: ${widget.note}', kind: BannerKind.warning),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(context, [for (var i = 0; i < widget.items.length; i++) if (_sel[i]) widget.items[i]]), child: const Text('Seçilenleri ekle')),
      ],
    );
  }
}

/// İlaç ekleme/düzenleme.
class MedEditScreen extends StatefulWidget {
  const MedEditScreen({super.key, this.med});
  final Medication? med;
  @override
  State<MedEditScreen> createState() => _MedEditScreenState();
}

class _MedEditScreenState extends State<MedEditScreen> {
  late final m = widget.med;
  late final _name = TextEditingController(text: m?.name), _ing = TextEditingController(text: m?.activeIngredient), _strength = TextEditingController(text: m?.strength);
  late final _dose = TextEditingController(text: m?.doseText), _instr = TextEditingController(text: m?.instructions), _presc = TextEditingController(text: m?.prescriber);
  late final _stock = TextEditingController(text: m?.stockCount == null ? '' : TrFormat.num(m!.stockCount, decimals: 0)), _low = TextEditingController(text: m?.lowStock == null ? '' : TrFormat.num(m!.lowStock, decimals: 0));
  late final _notes = TextEditingController(text: m?.notes);
  late String? _form = m?.form;
  late String _unit = m?.stockUnit ?? 'tablet';
  late final List<String> _times = [...?m?.times];
  late DateTime _start = m?.startDate ?? DateTime.now();
  late DateTime? _end = m?.endDate;
  late bool _active = m?.active ?? true, _reminders = m?.reminders ?? true;
  final _key = GlobalKey<FormState>();

  static const forms = ['Tablet', 'Kapsül', 'Şurup', 'Damla', 'Sprey', 'İnhaler', 'Enjeksiyon', 'Krem/Merhem', 'Fitil', 'Toz/Saşe', 'Diğer'];

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final s = context.services;
    final med = Medication(
      id: m?.id,
      name: _name.text.trim(),
      activeIngredient: _nz(_ing.text),
      form: _form,
      strength: _nz(_strength.text),
      doseText: _nz(_dose.text),
      instructions: _nz(_instr.text),
      times: (_times..sort()),
      startDate: _start,
      endDate: _end,
      prescriber: _nz(_presc.text),
      stockCount: TrFormat.parseNum(_stock.text),
      stockUnit: _unit,
      lowStock: TrFormat.parseNum(_low.text),
      active: _active,
      reminders: _reminders,
      notes: _nz(_notes.text),
    );
    final id = await s.repo.saveMedication(med);
    med.id = id;
    var scheduled = 0;
    if (med.reminders && med.active && med.times.isNotEmpty) {
      await s.notifications.requestPermission();
      scheduled = await s.notifications.scheduleMedication(med);
    } else {
      await s.notifications.cancelMedication(id);
    }
    if (!mounted) return;
    if (med.reminders && med.times.isNotEmpty && scheduled == 0) {
      toast(context, 'İlaç kaydedildi ancak bildirim planlanamadı: ${s.notifications.lastError ?? 'izin verilmemiş olabilir'}.', error: true);
    } else {
      toast(context, scheduled > 0 ? 'Kaydedildi • $scheduled günlük hatırlatma kuruldu' : 'Kaydedildi');
    }
    Navigator.pop(context, true);
  }

  String? _nz(String s) => s.trim().isEmpty ? null : s.trim();

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: m == null ? 'İlaç ekle' : 'İlacı düzenle',
      icon: Icons.medication_rounded,
      color: CategoryColors.treatment,
      actions: [
        if (m != null)
          IconButton(
            tooltip: 'Sil',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              if (!await confirm(context, title: 'İlaç silinsin mi?', message: '${m!.name} ve tüm doz kayıtları silinecek.', ok: 'Sil', danger: true)) return;
              await context.services.notifications.cancelMedication(m!.id!);
              await context.repo.deleteMedication(m!.id!);
              if (mounted) Navigator.pop(context, true);
            },
          ),
      ],
      body: Form(
        key: _key,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'İlaç adı *'), validator: (v) => (v ?? '').trim().isEmpty ? 'İlaç adı gerekli' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _ing, decoration: const InputDecoration(labelText: 'Etken madde', helperText: 'Alerji ve etkileşim kontrolü için önerilir')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextFormField(controller: _strength, decoration: const InputDecoration(labelText: 'Güç (ör. 500 mg)'))),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: forms.contains(_form) ? _form : null,
                decoration: const InputDecoration(labelText: 'Form'),
                items: [for (final f in forms) DropdownMenuItem(value: f, child: Text(f))],
                onChanged: (v) => setState(() => _form = v),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextFormField(controller: _dose, decoration: const InputDecoration(labelText: 'Doz (hekiminizin önerdiği şekilde, ör. 1 tablet)')),
          const SizedBox(height: 12),
          TextFormField(controller: _instr, decoration: const InputDecoration(labelText: 'Kullanım talimatı (ör. tok karnına)')),
          const SectionTitle('Kullanım saatleri ve hatırlatma'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final tm in _times) InputChip(label: Text(tm), onDeleted: () => setState(() => _times.remove(tm))),
            ActionChip(
              avatar: const Icon(Icons.add_alarm_rounded, size: 18),
              label: const Text('Saat ekle'),
              onPressed: () async {
                final tm = await pickTime(context, initial: const TimeOfDay(hour: 9, minute: 0));
                if (tm == null) return;
                final s = '${tm.hour.toString().padLeft(2, '0')}:${tm.minute.toString().padLeft(2, '0')}';
                if (!_times.contains(s)) setState(() => _times.add(s));
              },
            ),
          ]),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _reminders, onChanged: (v) => setState(() => _reminders = v), title: const Text('Hatırlatma bildirimleri')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _active, onChanged: (v) => setState(() => _active = v), title: const Text('Aktif tedavi')),
          Row(children: [
            Expanded(child: DateTimeField(label: 'Başlangıç', value: _start, dateOnly: true, onChanged: (d) => setState(() => _start = d))),
            const SizedBox(width: 12),
            Expanded(
              child: _end == null
                  ? OutlinedButton.icon(
                      onPressed: () async {
                        final d = await pickDate(context, initial: DateTime.now().add(const Duration(days: 7)));
                        if (d != null) setState(() => _end = d);
                      },
                      icon: const Icon(Icons.event_rounded),
                      label: const Text('Bitiş tarihi ekle'),
                    )
                  : DateTimeField(label: 'Bitiş', value: _end!, dateOnly: true, onChanged: (d) => setState(() => _end = d)),
            ),
          ]),
          const SectionTitle('İlaç envanteri'),
          Row(children: [
            Expanded(child: NumberField(controller: _stock, label: 'Eldeki miktar', decimal: false)),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _unit,
                decoration: const InputDecoration(labelText: 'Birim'),
                items: [for (final u in ['tablet', 'kapsül', 'ml', 'doz', 'adet', 'ampul', 'saşe']) DropdownMenuItem(value: u, child: Text(u))],
                onChanged: (v) => setState(() => _unit = v ?? 'tablet'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: NumberField(controller: _low, label: 'Uyarı eşiği', decimal: false)),
          ]),
          const SizedBox(height: 12),
          TextFormField(controller: _presc, decoration: const InputDecoration(labelText: 'Reçete eden hekim / birim')),
          const SizedBox(height: 12),
          TextFormField(controller: _notes, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Notlar')),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Kaydet')),
          const DisclaimerText(text: 'Doz ve kullanım bilgileri yalnızca hekiminizin/eczacınızın talimatına göre girilmelidir. Uygulama doz önerisi yapmaz.'),
        ]),
      ),
    );
  }
}

/// İlaç bilgisi (openFDA etiketleri) ve AI destekli etkileşim değerlendirmesi.
class MedInfoTab extends StatefulWidget {
  const MedInfoTab({super.key, required this.meds});
  final List<Medication> meds;
  @override
  State<MedInfoTab> createState() => _MedInfoTabState();
}

class _MedInfoTabState extends State<MedInfoTab> {
  final _q = TextEditingController();
  bool _busy = false;
  Map<String, String>? _label;
  String? _labelError;
  AiResponse? _inter;
  String? _interErr;

  static const trToEn = {
    'parasetamol': 'acetaminophen', 'asetilsalisilik asit': 'aspirin', 'amoksisilin': 'amoxicillin', 'metformin': 'metformin', 'atorvastatin': 'atorvastatin',
    'ramipril': 'ramipril', 'amlodipin': 'amlodipine', 'levotiroksin': 'levothyroxine', 'omeprazol': 'omeprazole', 'pantoprazol': 'pantoprazole',
    'metoprolol': 'metoprolol', 'losartan': 'losartan', 'varfarin': 'warfarin', 'klopidogrel': 'clopidogrel', 'sertralin': 'sertraline', 'essitalopram': 'escitalopram',
    'deksketoprofen': 'dexketoprofen', 'diklofenak': 'diclofenac', 'naproksen': 'naproxen', 'setirizin': 'cetirizine', 'desloratadin': 'desloratadine',
    'montelukast': 'montelukast', 'salbutamol': 'albuterol', 'insülin': 'insulin', 'furosemid': 'furosemide', 'hidroklorotiyazid': 'hydrochlorothiazide',
    'rosuvastatin': 'rosuvastatin', 'valsartan': 'valsartan', 'kandesartan': 'candesartan', 'gabapentin': 'gabapentin', 'pregabalin': 'pregabalin',
    'siprofloksasin': 'ciprofloxacin', 'azitromisin': 'azithromycin', 'klaritromisin': 'clarithromycin', 'sefuroksim': 'cefuroxime', 'apiksaban': 'apixaban', 'rivaroksaban': 'rivaroxaban',
  };

  Future<void> _lookup([String? name]) async {
    final raw = (name ?? _q.text).trim();
    if (raw.isEmpty) return;
    setState(() {
      _busy = true;
      _label = null;
      _labelError = null;
    });
    var en = trToEn[raw.toLowerCase()] ?? raw.toLowerCase();
    try {
      var res = await _fda(en);
      if (res == null && context.read<AppState>().aiConsent) {
        try {
          final j = await context.services.healthAi.askJson('"$raw" ilacının/etken maddesinin uluslararası İngilizce jenerik (INN/USAN) adını ver. Bilmiyorsan null. Biçim: {"generic_en": "..."}', includeHistory: false);
          final g = j['generic_en'] as String?;
          if (g != null && g.trim().isNotEmpty) {
            en = g.trim().toLowerCase();
            res = await _fda(en);
          }
        } catch (_) {}
      }
      setState(() {
        _label = res;
        if (res == null) _labelError = '"$raw" için openFDA etiket kaydı bulunamadı. Türkiye\'deki ürün bilgileri için kutu içindeki kullanma talimatını veya eczacınızı esas alın.';
      });
    } catch (_) {
      setState(() => _labelError = 'İlaç bilgi servisine (openFDA) şu anda ulaşılamıyor.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map<String, String>?> _fda(String generic) async {
    final uri = Uri.parse('https://api.fda.gov/drug/label.json?search=openfda.generic_name:"${Uri.encodeComponent(generic)}"&limit=1');
    final r = await http.get(uri).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final results = j['results'] as List?;
    if (results == null || results.isEmpty) return null;
    final x = results.first as Map<String, dynamic>;
    String? f(String k) => (x[k] is List && (x[k] as List).isNotEmpty) ? ((x[k] as List).first as String) : null;
    String clip(String? s) => s == null ? '' : (s.length > 1200 ? '${s.substring(0, 1200)}…' : s);
    final eff = x['effective_time'] as String?;
    return {
      'generic': generic,
      'brand': ((x['openfda'] as Map?)?['brand_name'] as List?)?.join(', ') ?? '',
      'indications': clip(f('indications_and_usage')),
      'warnings': clip(f('warnings') ?? f('warnings_and_cautions') ?? f('boxed_warning')),
      'interactions': clip(f('drug_interactions')),
      'date': eff == null || eff.length < 8 ? '' : '${eff.substring(6, 8)}.${eff.substring(4, 6)}.${eff.substring(0, 4)}',
    };
  }

  Future<void> _interactions() async {
    final active = widget.meds.where((m) => m.active).toList();
    if (active.length < 2) {
      toast(context, 'Etkileşim değerlendirmesi için en az 2 aktif ilaç gerekli.');
      return;
    }
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _inter = null;
      _interErr = null;
    });
    try {
      final s = context.services;
      final list = active.map((m) => '${m.name}${m.activeIngredient != null ? ' (${m.activeIngredient})' : ''}').join(', ');
      final r = await s.healthAi.ask(
        'Şu ilaçlar arasında bilinen önemli etkileşimleri genel bilgi düzeyinde özetle: $list. Her olası etkileşim için mekanizmayı ve neden önemli olduğunu kısaca açıkla, '
        'emin olmadığın durumları belirt. Doz değiştirme veya ilaç bırakma önerisi verme; kullanıcıyı eczacısına/hekimine yönlendir. Gıda ve alkol etkileşimlerini de ekle.',
        module: 'İlaç etkileşimleri',
        includeHistory: s.state.aiShareHistory,
      );
      setState(() => _inter = r);
    } on AiException catch (e) {
      setState(() => _interErr = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('İlaç bilgisi ara', style: t.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Kaynak: ABD Gıda ve İlaç Dairesi (FDA) resmi ilaç etiketleri — openFDA (İngilizce). Türkiye\'deki ürünler için kullanma talimatı esastır.', style: t.textTheme.bodySmall),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _q, decoration: const InputDecoration(hintText: 'Etken madde (ör. metformin, parasetamol)'), onSubmitted: (_) => _lookup())),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: _busy ? null : _lookup, icon: const Icon(Icons.search_rounded)),
          ]),
          if (widget.meds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in widget.meds.where((m) => m.active)) ActionChip(label: Text(m.activeIngredient ?? m.name), onPressed: () => _lookup(m.activeIngredient ?? m.name)),
            ]),
          ],
        ]),
      ),
      if (_busy) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
      if (_labelError != null) Padding(padding: const EdgeInsets.only(top: 12), child: InfoBanner(_labelError!, kind: BannerKind.warning)),
      if (_label != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_label!['generic']!.toUpperCase(), style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              if (_label!['brand']!.isNotEmpty) Text('ABD ticari adları: ${_label!['brand']}', style: t.textTheme.bodySmall),
              for (final e in [('Endikasyonlar', 'indications'), ('Uyarılar', 'warnings'), ('İlaç etkileşimleri', 'interactions')])
                if (_label![e.$2]!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(e.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(_label![e.$2]!, style: t.textTheme.bodySmall),
                ],
              const SizedBox(height: 10),
              Text('Kaynak: U.S. FDA, openFDA Drug Label API — https://open.fda.gov • Etiket tarihi: ${_label!['date']}', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ]),
          ),
        ),
      const SizedBox(height: 16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Etkileşim değerlendirmesi', style: t.textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text('Aktif ilaçlarınız arasındaki olası etkileşimleri AI ile genel bilgi düzeyinde inceleyin. Sonuçlar mutlaka eczacınızla doğrulanmalıdır.'),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: _busy ? null : _interactions, icon: const Icon(Icons.compare_arrows_rounded), label: const Text('Aktif ilaçlarımı değerlendir')),
        ]),
      ),
      if (_interErr != null) Padding(padding: const EdgeInsets.only(top: 12), child: InfoBanner(_interErr!, kind: BannerKind.warning)),
      if (_inter != null) Padding(padding: const EdgeInsets.only(top: 12), child: AiAnswerCard(text: _inter!.text, provider: _inter!.provider, title: 'Olası etkileşimler')),
    ]);
  }
}
