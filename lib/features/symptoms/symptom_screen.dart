import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ai/ai_service.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/pdf_service.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';
import '../../data/symptom_catalog.dart';
import 'body_map.dart';

/// Belirti ve hastalık değerlendirme merkezi — kısa, akıllı akış; kesin teşhis yok.
class SymptomScreen extends StatefulWidget {
  const SymptomScreen({super.key});
  @override
  State<SymptomScreen> createState() => _SymptomScreenState();
}

class _SymptomScreenState extends State<SymptomScreen> {
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await context.repo.assessments();
    if (mounted) setState(() => _history = h);
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Belirti Değerlendirme Merkezi',
      subtitle: '"Ne hastalığım olabilir?" sorusuna güvenli yaklaşım',
      icon: Icons.person_search_rounded,
      color: CategoryColors.ai,
      fab: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SymptomFlow()));
          _load();
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni değerlendirme'),
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const GradientHeader(
          title: 'Belirtilerinizi birlikte değerlendirelim',
          subtitle: 'Vücut haritasından bölge seçin, belirtileri işaretleyin, birkaç kısa soruyu yanıtlayın. Acil işaretler anında gösterilir; olası açıklamalar ve uygun uzmanlık alanı sunulur.',
          icon: Icons.health_and_safety_rounded,
        ),
        const SizedBox(height: 12),
        const InfoBanner('Bu değerlendirme tanı koymaz. Göğüs ağrısı, nefes darlığı, felç belirtileri, bilinç kaybı veya şiddetli kanama varsa beklemeden 112\'yi arayın.', kind: BannerKind.warning),
        const SectionTitle('Önceki değerlendirmeler', icon: Icons.history_rounded),
        if (_history.isEmpty) const EmptyState(icon: Icons.assignment_outlined, title: 'Henüz değerlendirme yok'),
        for (final h in _history)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AssessmentResult(record: h)));
                _load();
              },
              child: Row(children: [
                Icon(Icons.assignment_rounded, color: _urgencyColor(h['urgency'] as String?)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(((h['data'] as Map)['symptom_names'] as List? ?? []).take(3).join(', '), style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${TrFormat.dateTime(h['created_at'] as DateTime)}${h['specialty'] != null ? ' • ${h['specialty']}' : ''}'),
                  ]),
                ),
                if (h['urgency'] != null) StatusChip(h['urgency'] as String, color: _urgencyColor(h['urgency'] as String?)),
              ]),
            ),
          ),
      ]),
    );
  }
}

Color _urgencyColor(String? u) => switch (u) {
      'acil' => AppColors.danger,
      'bugün' => AppColors.orange,
      'birkaç gün içinde' => AppColors.warning,
      'rutin' => AppColors.success,
      _ => AppColors.info,
    };

class SymptomFlow extends StatefulWidget {
  const SymptomFlow({super.key});
  @override
  State<SymptomFlow> createState() => _SymptomFlowState();
}

class _SymptomFlowState extends State<SymptomFlow> {
  int _step = 0;
  final Set<String> _regions = {};
  final Set<String> _symptoms = {};
  final _free = TextEditingController();
  double _severity = 5;
  String _onset = 'yavaş';
  DateTime _start = DateTime.now().subtract(const Duration(days: 1));
  String _pattern = 'sürekli';
  String _trend = 'aynı';
  final _fever = TextEditingController();
  final _extra = TextEditingController();
  bool _back = false;

  List<String> get _flags => SymptomCatalog.redFlags(_symptoms, severity: _severity.round(), fever: TrFormat.parseNum(_fever.text), onset: _onset);

  Map<String, dynamic> _data() => {
        'regions': _regions.toList(),
        'region_names': [for (final r in _regions) SymptomCatalog.region(r)?.name ?? r],
        'symptoms': _symptoms.toList(),
        'symptom_names': [for (final s in _symptoms) SymptomCatalog.byKey(s)?.name ?? s, if (_free.text.trim().isNotEmpty) _free.text.trim()],
        'severity': _severity.round(),
        'onset': _onset,
        'start': _start.toIso8601String(),
        'pattern': _pattern,
        'trend': _trend,
        'fever': TrFormat.parseNum(_fever.text),
        'extra': _extra.text.trim(),
      };

  Future<void> _finish() async {
    final repo = context.repo;
    final data = _data();
    final flags = _flags;
    final id = await repo.saveAssessment(data, redFlags: flags, urgency: flags.isNotEmpty ? 'acil' : null);
    if (!mounted) return;
    final rec = (await repo.assessments()).firstWhere((e) => e['id'] == id);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AssessmentResult(record: rec, runAi: true)));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final steps = ['Bölge', 'Belirtiler', 'Ayrıntılar', 'Özet'];
    final flags = _flags;
    return ModuleScaffold(
      title: 'Yeni değerlendirme',
      subtitle: 'Adım ${_step + 1}/4 — ${steps[_step]}',
      icon: Icons.person_search_rounded,
      color: CategoryColors.ai,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LinearProgressIndicator(value: (_step + 1) / 4, minHeight: 6, borderRadius: BorderRadius.circular(6)),
        const SizedBox(height: 16),
        if (flags.isNotEmpty) ...[
          InfoBanner(
            'Seçtikleriniz acil değerlendirme gerektirebilir:\n• ${flags.join('\n• ')}\n\nBeklemeyin: 112\'yi arayın veya en yakın acil servise gidin.',
            kind: BannerKind.danger,
            title: 'ACİL UYARI',
            action: '112\'yi ara',
            onAction: () => launchUrl(Uri.parse('tel:112')),
          ),
          const SizedBox(height: 12),
        ],
        if (_step == 0) ...[
          Text('Belirtiniz nerede?', style: t.textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text('Vücut haritasına dokunun veya listeden seçin (birden fazla seçebilirsiniz).'),
          const SizedBox(height: 12),
          Center(
            child: SegmentedButton<bool>(
              segments: const [ButtonSegment(value: false, label: Text('Ön')), ButtonSegment(value: true, label: Text('Arka'))],
              selected: {_back},
              onSelectionChanged: (v) => setState(() => _back = v.first),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 260,
              height: 440,
              child: BodyMap(back: _back, selected: _regions, onToggle: (k) => setState(() => _regions.contains(k) ? _regions.remove(k) : _regions.add(k))),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in SymptomCatalog.regions)
              FilterChip(label: Text(r.name), selected: _regions.contains(r.key), onSelected: (v) => setState(() => v ? _regions.add(r.key) : _regions.remove(r.key))),
          ]),
        ],
        if (_step == 1) ...[
          Text('Hangi belirtiler var?', style: t.textTheme.titleLarge),
          const SizedBox(height: 12),
          for (final r in _regions) ...[
            Text(SymptomCatalog.region(r)?.name ?? r, style: t.textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in SymptomCatalog.forRegions([r]))
                FilterChip(
                  label: Text(s.name),
                  avatar: s.redFlag ? const Icon(Icons.priority_high_rounded, size: 16, color: AppColors.danger) : null,
                  selected: _symptoms.contains(s.key),
                  onSelected: (v) => setState(() => v ? _symptoms.add(s.key) : _symptoms.remove(s.key)),
                ),
            ]),
            const SizedBox(height: 14),
          ],
          TextField(controller: _free, decoration: const InputDecoration(labelText: 'Listede olmayan belirti (isteğe bağlı)')),
          if (_symptoms.contains('kendine_zarar')) const Padding(padding: EdgeInsets.only(top: 12), child: CrisisCard()),
        ],
        if (_step == 2) ...[
          Text('Birkaç kısa soru', style: t.textTheme.titleLarge),
          const SizedBox(height: 12),
          LabeledSlider(label: 'En rahatsız edici belirtinin şiddeti', value: _severity, onChanged: (v) => setState(() => _severity = v), lowLabel: 'Hafif', highLabel: 'Dayanılmaz', color: _severity >= 7 ? AppColors.danger : AppColors.turquoise),
          const SizedBox(height: 8),
          DateTimeField(label: 'Ne zaman başladı?', value: _start, dateOnly: true, onChanged: (d) => setState(() => _start = d)),
          const SizedBox(height: 12),
          _choice('Nasıl başladı?', ['ani', 'yavaş'], _onset, (v) => _onset = v, labels: {'ani': 'Aniden (dakikalar içinde)', 'yavaş': 'Yavaş yavaş'}),
          _choice('Sıklığı', ['sürekli', 'aralıklı', 'tek sefer'], _pattern, (v) => _pattern = v),
          _choice('Gidişatı', ['iyileşiyor', 'aynı', 'kötüleşiyor'], _trend, (v) => _trend = v),
          if (_symptoms.contains('ates') || _regions.contains('genel'))
            Padding(padding: const EdgeInsets.only(top: 8), child: NumberField(controller: _fever, label: 'Ölçülen en yüksek ateş (varsa)', unit: '°C')),
          const SizedBox(height: 12),
          TextField(controller: _extra, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Eklemek istedikleriniz (tetikleyiciler, aldığınız ilaçlar vb.)')),
        ],
        if (_step == 3) ...[
          Text('Özet', style: t.textTheme.titleLarge),
          const SizedBox(height: 12),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Bölgeler: ${_data()['region_names'].join(', ')}'),
              const SizedBox(height: 4),
              Text('Belirtiler: ${_data()['symptom_names'].join(', ')}'),
              const SizedBox(height: 4),
              Text('Şiddet: ${_severity.round()}/10 • Başlangıç: ${TrFormat.date(_start)} ($_onset) • $_pattern • $_trend'),
              if (TrFormat.parseNum(_fever.text) != null) Text('Ateş: ${_fever.text} °C'),
            ]),
          ),
          const SizedBox(height: 12),
          const Text('Devam ettiğinizde değerlendirme kaydedilir ve (onay vermişseniz) yapay zekâ ile olası açıklamalar, aciliyet ve uygun uzmanlık alanı hazırlanır. Sağlık geçmişiniz izin ayarınıza göre dikkate alınır.'),
        ],
        const SizedBox(height: 20),
        Row(children: [
          if (_step > 0) OutlinedButton(onPressed: () => setState(() => _step--), child: const Text('Geri')),
          const Spacer(),
          FilledButton.icon(
            onPressed: () {
              if (_step == 0 && _regions.isEmpty) return toast(context, 'En az bir bölge seçin.', error: true);
              if (_step == 1 && _symptoms.isEmpty && _free.text.trim().isEmpty) return toast(context, 'En az bir belirti seçin veya yazın.', error: true);
              if (_step < 3) {
                setState(() => _step++);
              } else {
                _finish();
              }
            },
            icon: Icon(_step < 3 ? Icons.arrow_forward_rounded : Icons.auto_awesome_rounded),
            label: Text(_step < 3 ? 'Devam' : 'Değerlendir'),
          ),
        ]),
      ]),
    );
  }

  Widget _choice(String title, List<String> opts, String value, void Function(String) set, {Map<String, String>? labels}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final o in opts) ChoiceChip(label: Text(labels?[o] ?? o[0].toUpperCase() + o.substring(1)), selected: value == o, onSelected: (_) => setState(() => set(o))),
          ]),
        ]),
      );
}

/// Değerlendirme sonucu: kırmızı bayraklar, AI olasılıkları, belirsizlikler, aciliyet, uzmanlık, karşılaştırma, PDF.
class AssessmentResult extends StatefulWidget {
  const AssessmentResult({super.key, required this.record, this.runAi = false});
  final Map<String, dynamic> record;
  final bool runAi;
  @override
  State<AssessmentResult> createState() => _AssessmentResultState();
}

class _AssessmentResultState extends State<AssessmentResult> {
  late Map<String, dynamic>? _ai = widget.record['ai'] as Map<String, dynamic>?;
  bool _busy = false;
  String? _err;
  List<Map<String, dynamic>> _previous = [];

  Map<String, dynamic> get _data => Map<String, dynamic>.from(widget.record['data'] as Map);
  List<String> get _flags => List<String>.from(widget.record['red_flags'] as List? ?? []);

  @override
  void initState() {
    super.initState();
    _loadPrevious();
    if (widget.runAi && _ai == null) WidgetsBinding.instance.addPostFrameCallback((_) => _analyze());
  }

  Future<void> _loadPrevious() async {
    final all = await context.repo.assessments();
    final regions = Set<String>.from(_data['regions'] as List? ?? []);
    final created = widget.record['created_at'] as DateTime;
    final prev = all.where((a) => a['id'] != widget.record['id'] && (a['created_at'] as DateTime).isBefore(created) && Set<String>.from((a['data'] as Map)['regions'] as List? ?? []).intersection(regions).isNotEmpty).toList();
    if (mounted) setState(() => _previous = prev.take(3).toList());
  }

  Future<void> _analyze() async {
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    final d = _data;
    final prevText = _previous.map((p) => '${TrFormat.date(p['created_at'] as DateTime)}: ${((p['data'] as Map)['symptom_names'] as List).join(', ')} (sonuç: ${p['specialty'] ?? '-'})').join('; ');
    try {
      final s = context.services;
      final j = await s.healthAi.askJson(
        'Kullanıcının belirtilerini değerlendir. KESİN TEŞHİS KOYMA. Olası açıklamaları olasılık düzeyiyle sun.\n'
        'Bölgeler: ${(d['region_names'] as List).join(', ')}\nBelirtiler: ${(d['symptom_names'] as List).join(', ')}\n'
        'Şiddet: ${d['severity']}/10, başlangıç: ${TrFormat.date(DateTime.parse(d['start'] as String))} (${d['onset']}), sıklık: ${d['pattern']}, gidiş: ${d['trend']}'
        '${d['fever'] != null ? ', ateş ${d['fever']} °C' : ''}\nEk bilgi: ${d['extra']}\n'
        'Yerel kırmızı bayraklar: ${_flags.isEmpty ? 'yok' : _flags.join('; ')}\nÖnceki benzer değerlendirmeler: ${prevText.isEmpty ? 'yok' : prevText}\n\n'
        'Biçim: {"summary":"","possibilities":[{"name":"","likelihood":"düşük|orta|yüksek","explanation":"","supporting":[""],"against":[""]}],'
        '"uncertainties":[""],"urgency":"acil|bugün|birkaç gün içinde|rutin","urgency_reason":"","specialty":"","self_care":[""],"warning_signs":[""],"doctor_questions":[""],"comparison":""}',
        module: 'Belirti değerlendirme',
        includeHistory: s.state.aiShareHistory,
        task: 'symptoms',
      );
      // Yerel kırmızı bayrak varsa aciliyet asla düşürülmez.
      if (_flags.isNotEmpty) j['urgency'] = 'acil';
      final summary = (j['summary'] as String?) ?? '';
      await s.repo.updateAssessmentAi(widget.record['id'] as int, j, j['urgency'] as String?, j['specialty'] as String?, summary);
      setState(() => _ai = j);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pdf() async {
    final s = context.services;
    final d = _data;
    final ai = _ai;
    final f = await s.pdf.build(title: 'Belirti Değerlendirme Raporu', profile: s.state.profile, sections: [
      PdfSection('Belirtiler', bullets: [
        'Bölgeler: ${(d['region_names'] as List).join(', ')}',
        'Belirtiler: ${(d['symptom_names'] as List).join(', ')}',
        'Şiddet: ${d['severity']}/10',
        'Başlangıç: ${TrFormat.date(DateTime.parse(d['start'] as String))} (${d['onset']}), ${d['pattern']}, ${d['trend']}',
        if (d['fever'] != null) 'Ateş: ${TrFormat.num(d['fever'] as num)} °C',
        if ((d['extra'] as String?)?.isNotEmpty == true) 'Not: ${d['extra']}',
      ]),
      if (_flags.isNotEmpty) PdfSection('Acil uyarılar (yerel kural)', bullets: _flags),
      if (ai != null) ...[
        PdfSection('Özet (AI, bilgilendirme amaçlı)', paragraphs: [ai['summary'] as String? ?? '']),
        PdfSection('Olası açıklamalar', bullets: [for (final p in (ai['possibilities'] as List? ?? []).whereType<Map>()) '${p['name']} (${p['likelihood']}): ${p['explanation']}']),
        PdfSection('Aciliyet ve yönlendirme', paragraphs: ['Aciliyet: ${ai['urgency']} — ${ai['urgency_reason'] ?? ''}', 'Uygun uzmanlık: ${ai['specialty'] ?? '-'}']),
        if ((ai['doctor_questions'] as List?)?.isNotEmpty == true) PdfSection('Hekime sorulabilecek sorular', bullets: List<String>.from(ai['doctor_questions'] as List)),
      ],
    ]);
    await s.files.share(f.path, text: 'Belirti değerlendirme raporum');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final d = _data;
    final ai = _ai;
    List<String> list(String k) => ai == null ? [] : List<String>.from((ai[k] as List?)?.whereType<String>() ?? []);
    return ModuleScaffold(
      title: 'Değerlendirme sonucu',
      subtitle: TrFormat.dateTime(widget.record['created_at'] as DateTime),
      icon: Icons.assignment_turned_in_rounded,
      color: CategoryColors.ai,
      actions: [
        IconButton(tooltip: 'Doktor için PDF', onPressed: _pdf, icon: const Icon(Icons.picture_as_pdf_rounded)),
        IconButton(
          tooltip: 'Sil',
          onPressed: () async {
            if (!await confirm(context, title: 'Değerlendirme silinsin mi?', message: 'Bu kayıt kalıcı olarak silinecek.', ok: 'Sil', danger: true)) return;
            await context.repo.deleteAssessment(widget.record['id'] as int);
            if (mounted) Navigator.pop(context);
          },
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_flags.isNotEmpty) ...[
          InfoBanner('• ${_flags.join('\n• ')}\n\nBu belirtiler acil değerlendirme gerektirebilir. Hemen 112\'yi arayın veya en yakın acil servise başvurun.',
              kind: BannerKind.danger, title: 'ACİL', action: '112\'yi ara', onAction: () => launchUrl(Uri.parse('tel:112'))),
          const SizedBox(height: 12),
        ],
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Belirtileriniz', style: t.textTheme.titleMedium),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final s in d['symptom_names'] as List) Chip(label: Text('$s'))]),
            const SizedBox(height: 6),
            Text('Şiddet ${d['severity']}/10 • ${TrFormat.date(DateTime.parse(d['start'] as String))} • ${d['onset']} • ${d['pattern']} • ${d['trend']}'),
          ]),
        ),
        const SizedBox(height: 12),
        if (_busy) const BusyOverlay(message: 'Belirtiler değerlendiriliyor…'),
        if (_err != null) InfoBanner(_err!, kind: BannerKind.warning, action: 'Tekrar dene', onAction: _analyze),
        if (ai == null && !_busy && _err == null) FilledButton.icon(onPressed: _analyze, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('AI ile değerlendir')),
        if (ai != null) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: _urgencyColor(ai['urgency'] as String?).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18), border: Border.all(color: _urgencyColor(ai['urgency'] as String?))),
            child: Row(children: [
              Icon(Icons.speed_rounded, color: _urgencyColor(ai['urgency'] as String?), size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Aciliyet: ${(ai['urgency'] as String? ?? '-').toUpperCase()}', style: TextStyle(fontWeight: FontWeight.w900, color: _urgencyColor(ai['urgency'] as String?))),
                  Text(ai['urgency_reason'] as String? ?? ''),
                  if (ai['specialty'] != null) Text('Önerilen uzmanlık alanı: ${ai['specialty']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if ((ai['summary'] as String?)?.isNotEmpty == true) AppCard(child: RichMarkdown(ai['summary'] as String)),
          const SectionTitle('Olası açıklamalar (teşhis değildir)'),
          for (final p in (ai['possibilities'] as List? ?? []).whereType<Map>())
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${p['name']}', style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                    StatusChip('Olasılık: ${p['likelihood']}', color: p['likelihood'] == 'yüksek' ? AppColors.orange : p['likelihood'] == 'orta' ? AppColors.warning : AppColors.info),
                  ]),
                  const SizedBox(height: 4),
                  Text('${p['explanation'] ?? ''}'),
                  if ((p['supporting'] as List?)?.isNotEmpty == true) Text('✓ Destekleyen: ${(p['supporting'] as List).join(', ')}', style: const TextStyle(color: AppColors.success)),
                  if ((p['against'] as List?)?.isNotEmpty == true) Text('✗ Desteklemeyen: ${(p['against'] as List).join(', ')}', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                ]),
              ),
            ),
          if (list('uncertainties').isNotEmpty) _listCard('Belirsizlikler', Icons.help_outline_rounded, list('uncertainties')),
          if (list('warning_signs').isNotEmpty) _listCard('Bu belirtiler eklenirse acile başvurun', Icons.warning_rounded, list('warning_signs'), color: AppColors.danger),
          if (list('self_care').isNotEmpty) _listCard('Genel öneriler', Icons.spa_rounded, list('self_care')),
          if (list('doctor_questions').isNotEmpty) _listCard('Hekime sorabileceğiniz sorular', Icons.question_answer_rounded, list('doctor_questions')),
          if ((ai['comparison'] as String?)?.isNotEmpty == true) _listCard('Önceki değerlendirmelerle karşılaştırma', Icons.compare_arrows_rounded, [ai['comparison'] as String]),
          Text('Kaynak servis: ${ai['_provider'] ?? 'AI'}', style: t.textTheme.bodySmall),
        ],
        if (_previous.isNotEmpty) ...[
          const SectionTitle('Aynı bölgedeki önceki değerlendirmeler'),
          for (final p in _previous)
            ListTile(
              leading: const Icon(Icons.history_rounded),
              title: Text(((p['data'] as Map)['symptom_names'] as List).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${TrFormat.date(p['created_at'] as DateTime)} • şiddet ${(p['data'] as Map)['severity']}/10${p['urgency'] != null ? ' • ${p['urgency']}' : ''}'),
            ),
        ],
        const DisclaimerText(text: 'Bu değerlendirme bilgilendirme amaçlıdır ve tanı koymaz. Kırmızı bayrak kuralları yerel olarak çalışır; AI kullanılamasa bile acil uyarılar gösterilir.'),
      ]),
    );
  }

  Widget _listCard(String title, IconData icon, List<String> items, {Color color = AppColors.turquoise}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(icon, color: color), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w800))]),
            const SizedBox(height: 6),
            for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('• $i')),
          ]),
        ),
      );
}
