import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/pdf_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/lab_catalog.dart';
import '../../data/metrics.dart';
import '../settings/settings_screen.dart';

/// Kapsamlı sağlık profili: kimlik, kişisel geçmiş, kronik hastalık, alerji, ameliyat/tedavi, aile öyküsü ve aşılar.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<Condition> _conds = [];
  List<Vaccine> _vacs = [];
  int _v = -1;

  static const kinds = [
    ('kronik', 'Kronik hastalıklar', Icons.monitor_heart_outlined, AppColors.danger),
    ('alerji', 'Alerjiler', Icons.grass_rounded, AppColors.warning),
    ('ameliyat', 'Ameliyatlar', Icons.healing_rounded, AppColors.purple),
    ('tedavi', 'Tedavi geçmişi', Icons.medical_services_rounded, AppColors.info),
    ('gecmis', 'Kişisel sağlık geçmişi (geçirilmiş hastalık, yatış)', Icons.history_edu_rounded, AppColors.navy3),
    ('aile', 'Aile sağlık geçmişi', Icons.family_restroom_rounded, AppColors.success),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = context.watch<AppState>().dataVersion;
    if (v != _v) {
      _v = v;
      _load();
    }
  }

  Future<void> _load() async {
    final c = await context.repo.conditions();
    final v = await context.repo.vaccines();
    if (mounted) {
      setState(() {
      _conds = c;
      _vacs = v;
    });
    }
  }

  Future<void> _editCondition(String kind, [Condition? c]) async {
    final name = TextEditingController(text: c?.name), detail = TextEditingController(text: c?.detail), rel = TextEditingController(text: c?.relation);
    DateTime? date = c?.date;
    String? severity = c?.severity;
    bool active = c?.active ?? true;
    final label = kinds.firstWhere((k) => k.$1 == kind).$2;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(c == null ? '$label — ekle' : 'Düzenle'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: kind == 'alerji' ? 'Alerjen (ilaç, besin, madde)' : kind == 'aile' ? 'Hastalık' : 'Ad')),
                const SizedBox(height: 10),
                if (kind == 'aile') ...[
                  TextField(controller: rel, decoration: const InputDecoration(labelText: 'Yakınlık (ör. anne, baba, kardeş)')),
                  const SizedBox(height: 10),
                ],
                if (kind == 'alerji') ...[
                  DropdownButtonFormField<String>(
                    initialValue: severity,
                    decoration: const InputDecoration(labelText: 'Reaksiyon şiddeti'),
                    items: [for (final s in ['Hafif', 'Orta', 'Ağır', 'Anafilaksi']) DropdownMenuItem(value: s, child: Text(s))],
                    onChanged: (v) => setS(() => severity = v),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(controller: detail, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: kind == 'alerji' ? 'Reaksiyon (ör. kurdeşen, nefes darlığı)' : 'Ayrıntı / not')),
                const SizedBox(height: 10),
                if (kind != 'aile')
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_rounded),
                    title: Text(date == null ? 'Tarih ekle (isteğe bağlı)' : TrFormat.date(date)),
                    onTap: () async {
                      final d = await pickDate(ctx, initial: date ?? DateTime.now(), last: DateTime.now());
                      if (d != null) setS(() => date = d);
                    },
                  ),
                if (kind == 'kronik' || kind == 'tedavi') SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setS(() => active = v), title: const Text('Devam ediyor')),
              ]),
            ),
          ),
          actions: [
            if (c != null)
              TextButton(
                onPressed: () async {
                  await context.repo.deleteCondition(c.id!);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Sil', style: TextStyle(color: AppColors.danger)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await context.repo.saveCondition(Condition(
                  id: c?.id,
                  kind: kind,
                  name: name.text.trim(),
                  detail: detail.text.trim().isEmpty ? null : detail.text.trim(),
                  relation: rel.text.trim().isEmpty ? null : rel.text.trim(),
                  date: date,
                  severity: severity,
                  active: active,
                ));
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) context.read<AppState>().touch();
  }

  Future<void> _editVaccine([Vaccine? v]) async {
    final name = TextEditingController(text: v?.name), dose = TextEditingController(text: v?.dose), note = TextEditingController(text: v?.note);
    DateTime? date = v?.date, next = v?.nextDate;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(v == null ? 'Aşı ekle' : 'Aşıyı düzenle'),
          content: SizedBox(
            width: 460,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Autocomplete<String>(
                initialValue: TextEditingValue(text: v?.name ?? ''),
                optionsBuilder: (t) => ['Tetanoz-difteri (Td)', 'Grip (influenza)', 'Pnömokok', 'Hepatit B', 'Hepatit A', 'COVID-19', 'HPV', 'Zona (herpes zoster)', 'Kızamık-kızamıkçık-kabakulak (KKK)', 'Su çiçeği']
                    .where((e) => TrFormat.fold(e).contains(TrFormat.fold(t.text))),
                onSelected: (s) => name.text = s,
                fieldViewBuilder: (c, ctrl, fn, _) {
                  ctrl.addListener(() => name.text = ctrl.text);
                  return TextField(controller: ctrl, focusNode: fn, decoration: const InputDecoration(labelText: 'Aşı adı'));
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: dose, decoration: const InputDecoration(labelText: 'Doz (ör. 1. doz, rapel)')),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_available_rounded),
                title: Text(date == null ? 'Uygulama tarihi' : 'Uygulandı: ${TrFormat.date(date)}'),
                onTap: () async {
                  final d = await pickDate(ctx, initial: date ?? DateTime.now(), last: DateTime.now());
                  if (d != null) setS(() => date = d);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_repeat_rounded),
                title: Text(next == null ? 'Sonraki doz tarihi (isteğe bağlı)' : 'Sonraki: ${TrFormat.date(next)}'),
                onTap: () async {
                  final d = await pickDate(ctx, initial: next ?? DateTime.now().add(const Duration(days: 30)));
                  if (d != null) setS(() => next = d);
                },
              ),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Not')),
            ]),
          ),
          actions: [
            if (v != null)
              TextButton(
                onPressed: () async {
                  await context.repo.deleteVaccine(v.id!);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Sil', style: TextStyle(color: AppColors.danger)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await context.repo.saveVaccine(Vaccine(id: v?.id, name: name.text.trim(), date: date, dose: dose.text.trim().isEmpty ? null : dose.text.trim(), nextDate: next, note: note.text.trim().isEmpty ? null : note.text.trim()));
                if (next != null && ctx.mounted) {
                  await context.services.notifications.scheduleOnce(id: 500000 + DateTime.now().millisecondsSinceEpoch % 100000, at: DateTime(next!.year, next!.month, next!.day, 10), title: 'Aşı hatırlatması', body: '${name.text.trim()} için planlanan tarih bugün.');
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) context.read<AppState>().touch();
  }

  Future<void> _exportPdf() async {
    final s = context.services;
    final p = s.state.profile;
    final meds = await s.repo.medications(activeOnly: true);
    final labs = await s.repo.latestLabValues();
    final rows = <List<String>>[];
    for (final m in Metrics.vitals) {
      final l = await s.repo.latest(m.key);
      if (l != null) rows.add([m.label, '${TrFormat.num(l.value, decimals: m.decimals)}${l.value2 != null ? '/${l.value2!.round()}' : ''} ${m.unit}', TrFormat.date(l.at)]);
    }
    final f = await s.pdf.build(title: 'Kişisel Sağlık Özeti', profile: p, sections: [
      for (final k in kinds)
        if (_conds.any((c) => c.kind == k.$1))
          PdfSection(k.$2, bullets: [for (final c in _conds.where((c) => c.kind == k.$1)) [c.name, c.relation, c.severity, c.detail, if (c.date != null) TrFormat.date(c.date)].whereType<String>().join(' • ')]),
      if (meds.isNotEmpty) PdfSection('Kullanılan ilaçlar', bullets: [for (final m in meds) [m.name, m.strength, m.doseText, if (m.times.isNotEmpty) m.times.join(', ')].whereType<String>().join(' • ')]),
      if (rows.isNotEmpty) PdfSection('Son ölçümler', table: [['Ölçüm', 'Değer', 'Tarih'], ...rows]),
      if (labs.isNotEmpty)
        PdfSection('Son laboratuvar değerleri', table: [
          ['Test', 'Değer', 'Referans', 'Tarih'],
          for (final l in labs) [LabCatalog.byKey(l.testKey)?.name ?? l.testName, '${l.value == null ? (l.valueText ?? '') : TrFormat.num(l.value, decimals: 2)} ${l.unit ?? ''}', l.refText ?? '${TrFormat.num(l.refLow)}–${TrFormat.num(l.refHigh)}', TrFormat.date(l.reportDate)],
        ]),
      if (_vacs.isNotEmpty) PdfSection('Aşılar', bullets: [for (final v in _vacs) '${v.name} • ${TrFormat.date(v.date)}${v.dose != null ? ' • ${v.dose}' : ''}']),
    ]);
    await s.files.share(f.path, text: 'Sağlık özetim');
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final p = st.profile;
    final t = Theme.of(context);
    if (p == null) return const SizedBox.shrink();
    return ModuleScaffold(
      title: 'Sağlık Profili',
      subtitle: 'Kapsamlı kişisel sağlık kaydı',
      icon: Icons.account_circle_rounded,
      color: CategoryColors.personal,
      actions: [
        IconButton(tooltip: 'Sağlık özeti PDF', onPressed: _exportPdf, icon: const Icon(Icons.picture_as_pdf_rounded)),
        if (widget.embedded) IconButton(tooltip: 'Ayarlar', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())), icon: const Icon(Icons.settings_rounded)),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GradientHeader(
          title: p.fullName,
          subtitle: '${TrFormat.date(p.birthDate)} • ${p.age} yaş${p.sex != null ? ' • ${p.sex}' : ''}${p.bloodType != null ? ' • Kan grubu ${p.bloodType}' : ''}',
          icon: Icons.person_rounded,
          trailing: IconButton(icon: const Icon(Icons.edit_rounded, color: Colors.white), onPressed: () => _editBasics(p)),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (p.heightCm != null) Chip(avatar: const Icon(Icons.height_rounded, size: 16), label: Text('Boy ${TrFormat.cm(p.heightCm)}')),
          if (p.activityLevel != null) Chip(avatar: const Icon(Icons.directions_walk_rounded, size: 16), label: Text(p.activityLevel!)),
          Chip(avatar: const Icon(Icons.smoking_rooms_rounded, size: 16), label: Text(p.smoker ? 'Sigara kullanıyor' : 'Sigara kullanmıyor')),
          if (p.alcohol != null) Chip(avatar: const Icon(Icons.local_bar_rounded, size: 16), label: Text('Alkol: ${p.alcohol}')),
          for (final g in p.goals) Chip(avatar: const Icon(Icons.flag_rounded, size: 16, color: AppColors.turquoise), label: Text(g)),
        ]),
        for (final k in kinds) ...[
          SectionTitle(k.$2, icon: k.$3, action: 'Ekle', onAction: () => _editCondition(k.$1)),
          Builder(builder: (_) {
            final list = _conds.where((c) => c.kind == k.$1).toList();
            if (list.isEmpty) return AppCard(padding: const EdgeInsets.all(14), child: Text('Kayıt yok.', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)));
            return AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final c in list)
                  ListTile(
                    leading: Icon(k.$3, color: k.$4),
                    title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([c.relation, c.severity, c.detail, if (c.date != null) TrFormat.date(c.date), if ((k.$1 == 'kronik' || k.$1 == 'tedavi') && !c.active) 'sona erdi'].whereType<String>().join(' • ').ifEmpty('—')),
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: () => _editCondition(k.$1, c),
                  ),
              ]),
            );
          }),
        ],
        SectionTitle('Aşı kayıtları', icon: Icons.vaccines_rounded, action: 'Ekle', onAction: _editVaccine),
        if (_vacs.isEmpty)
          AppCard(padding: const EdgeInsets.all(14), child: Text('Aşı kaydı yok.', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)))
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final v in _vacs)
                ListTile(
                  leading: const Icon(Icons.vaccines_rounded, color: AppColors.turquoise),
                  title: Text(v.name),
                  subtitle: Text('${TrFormat.date(v.date)}${v.dose != null ? ' • ${v.dose}' : ''}${v.nextDate != null ? ' • sonraki ${TrFormat.date(v.nextDate)}' : ''}'),
                  onTap: () => _editVaccine(v),
                ),
            ]),
          ),
      ]),
    );
  }

  Future<void> _editBasics(Profile p) async {
    final first = TextEditingController(text: p.firstName), last = TextEditingController(text: p.lastName), h = TextEditingController(text: p.heightCm == null ? '' : TrFormat.num(p.heightCm));
    String? sex = p.sex, blood = p.bloodType, act = p.activityLevel, alc = p.alcohol;
    var smoker = p.smoker;
    final goals = {...p.goals};
    const goalOptions = ['Kilo vermek', 'Kilo almak', 'Daha iyi uyku', 'Daha fazla hareket', 'Stres yönetimi', 'Tansiyon kontrolü', 'Kan şekeri kontrolü', 'Sağlıklı beslenme', 'Sigarayı bırakmak', 'Düzenli check-up', 'Kas kazanmak', 'Daha fazla su içmek'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Temel bilgiler'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: first, decoration: const InputDecoration(labelText: 'Ad')),
                const SizedBox(height: 8),
                TextField(controller: last, decoration: const InputDecoration(labelText: 'Soyad')),
                const SizedBox(height: 8),
                const InfoBanner('Doğum tarihi giriş için kullanıldığından buradan değiştirilemez.'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(initialValue: sex, decoration: const InputDecoration(labelText: 'Cinsiyet'), items: [for (final s in ['kadın', 'erkek', 'belirtmek istemiyorum']) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => sex = v),
                const SizedBox(height: 8),
                NumberField(controller: h, label: 'Boy', unit: 'cm'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(initialValue: blood, decoration: const InputDecoration(labelText: 'Kan grubu'), items: [for (final s in ['0 Rh+', '0 Rh-', 'A Rh+', 'A Rh-', 'B Rh+', 'B Rh-', 'AB Rh+', 'AB Rh-']) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => blood = v),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(initialValue: act, decoration: const InputDecoration(labelText: 'Aktivite'), items: [for (final s in ['Hareketsiz', 'Az hareketli', 'Orta derecede aktif', 'Çok aktif']) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => act = v),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(initialValue: alc, decoration: const InputDecoration(labelText: 'Alkol'), items: [for (final s in ['Kullanmıyorum', 'Nadiren', 'Haftada birkaç kez', 'Her gün']) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => alc = v),
                SwitchListTile(contentPadding: EdgeInsets.zero, value: smoker, onChanged: (v) => setS(() => smoker = v), title: const Text('Sigara kullanıyorum')),
                const Align(alignment: Alignment.centerLeft, child: Text('Hedefler', style: TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final g in goalOptions) FilterChip(label: Text(g), selected: goals.contains(g), onSelected: (v) => setS(() => v ? goals.add(g) : goals.remove(g))),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    p
      ..firstName = first.text.trim().isEmpty ? p.firstName : first.text.trim()
      ..lastName = last.text.trim().isEmpty ? p.lastName : last.text.trim()
      ..sex = sex
      ..heightCm = TrFormat.parseNum(h.text) ?? p.heightCm
      ..bloodType = blood
      ..activityLevel = act
      ..alcohol = alc
      ..smoker = smoker
      ..goals = goals.toList();
    await context.read<AppState>().saveProfile(p);
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
