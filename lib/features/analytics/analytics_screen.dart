import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/pdf_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import '../../data/lab_catalog.dart';
import '../../data/metrics.dart';
import '../meds/meds_screen.dart';

class PeriodStat {
  PeriodStat(this.metric, this.current, this.previous, this.count, this.prevCount, this.points, this.slope, this.contexts);
  final MetricDef metric;
  final double? current, previous; // ortalamalar
  final int count, prevCount;
  final List<Measurement> points;
  final double? slope; // birim/gün
  final Set<String> contexts;
}

/// Longitudinal Health Intelligence — günlük/aylık/yıllık karşılaştırmalar, eğilimler, tedavi süreçleri.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, this.initialDays = 90});
  final int initialDays;
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late int _days = widget.initialDays;
  List<PeriodStat> _stats = [];
  Map<String, List<LabResult>> _labs = {};
  List<Medication> _meds = [];
  double? _adherence;
  int _sleepNights = 0, _moodCount = 0, _workoutCount = 0;
  double? _avgSleep, _avgMood;
  bool _loading = true, _busy = false;
  String? _ai, _aiProv, _err;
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

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = context.repo;
    final now = DateTime.now();
    final from = now.subtract(Duration(days: _days));
    final prevFrom = from.subtract(Duration(days: _days));
    final stats = <PeriodStat>[];
    for (final m in [Metrics.weight, Metrics.bp, Metrics.pulse, Metrics.glucose, Metrics.spo2, Metrics.waist, Metrics.temp, Metrics.steps]) {
      final all = await repo.measurements(m.key, since: prevFrom);
      final cur = all.where((x) => !x.at.isBefore(from)).toList();
      final prev = all.where((x) => x.at.isBefore(from)).toList();
      if (cur.isEmpty && prev.isEmpty) continue;
      double? avg(List<Measurement> l) => l.isEmpty ? null : l.map((e) => e.value).reduce((a, b) => a + b) / l.length;
      stats.add(PeriodStat(m, avg(cur), avg(prev), cur.length, prev.length, cur, trendPerDay([for (final x in cur) SeriesPoint(x.at, x.value)]), cur.map((e) => e.context).whereType<String>().toSet()));
    }
    final labs = <String, List<LabResult>>{};
    for (final k in await repo.labTestKeys()) {
      final h = await repo.labHistory(k);
      if (h.where((e) => e.value != null).length >= 2) labs[k] = h;
    }
    final meds = await repo.medications();
    var taken = 0, total = 0;
    for (var i = 0; i < _days && i < 120; i++) {
      final d = now.subtract(Duration(days: i));
      final ds = await DoseItem.forDay(repo, d);
      total += ds.length;
      taken += ds.where((x) => x.status == 'alindi').length;
    }
    final sleeps = await repo.sleepLogs(since: from);
    final moods = await repo.moods(since: from);
    final workouts = await repo.workouts(since: from);
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _labs = labs;
      _meds = meds;
      _adherence = total == 0 ? null : taken / total;
      _sleepNights = sleeps.length;
      _avgSleep = sleeps.isEmpty ? null : sleeps.map((e) => e.durationMin).reduce((a, b) => a + b) / sleeps.length;
      _moodCount = moods.length;
      _avgMood = moods.isEmpty ? null : moods.map((e) => e.mood).reduce((a, b) => a + b) / moods.length;
      _workoutCount = workouts.length;
      _loading = false;
    });
  }

  String _periodName() => switch (_days) { 7 => 'son 7 gün', 30 => 'son 30 gün', 90 => 'son 3 ay', 365 => 'son 1 yıl', _ => 'son $_days gün' };

  String _summaryText() {
    final b = StringBuffer();
    for (final s in _stats) {
      b.writeln('${s.metric.label}: ${_periodName()} ortalama ${TrFormat.num(s.current, decimals: s.metric.decimals)} (${s.count} ölçüm), önceki dönem ${TrFormat.num(s.previous, decimals: s.metric.decimals)} (${s.prevCount} ölçüm)'
          '${s.slope != null ? ', eğilim ${TrFormat.num(s.slope! * 7, decimals: 2)} ${s.metric.unit}/hafta' : ''}${s.contexts.isNotEmpty ? ', ölçüm koşulları: ${s.contexts.join('/')}' : ''}');
    }
    for (final e in _labs.entries) {
      b.writeln('${LabCatalog.byKey(e.key)?.name ?? e.value.first.testName}: ${e.value.map((x) => '${TrFormat.date(x.reportDate)} ${TrFormat.num(x.value, decimals: 2)} ${x.unit ?? ''}').join(' → ')}');
    }
    if (_adherence != null) b.writeln('İlaç uyumu: %${(_adherence! * 100).round()}');
    if (_avgSleep != null) b.writeln('Ortalama uyku: ${TrFormat.duration(_avgSleep!.round())} ($_sleepNights gece)');
    if (_avgMood != null) b.writeln('Ortalama duygu durumu: ${TrFormat.num(_avgMood)} / 5 ($_moodCount kayıt)');
    b.writeln('Antrenman sayısı: $_workoutCount');
    return b.toString();
  }

  Future<void> _explain() async {
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final s = context.services;
      final r = await s.healthAi.ask(
        '${_periodName()} için sağlık verilerimin uzun dönem eğilimlerini açıkla. Gelişme ve gerileme gösteren alanları ayır. '
        'Eksik verileri, az ölçüm sayısını ve ölçüm koşullarındaki farklılıkları mutlaka dikkate al. Birlikte değişen iki değerin birbirine NEDEN olduğunu iddia etme '
        '(korelasyon nedensellik değildir). Teşhis koyma.\n\n${_summaryText()}',
        module: 'Sağlık gelişim analizi',
        includeHistory: s.state.aiShareHistory,
      );
      setState(() {
        _ai = r.text;
        _aiProv = r.provider;
      });
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pdf() async {
    final s = context.services;
    final f = await s.pdf.build(title: 'Sağlık Gelişim Raporu (${_periodName()})', profile: s.state.profile, sections: [
      PdfSection('Ölçüm karşılaştırması', table: [
        ['Ölçüm', 'Bu dönem ort.', 'Önceki dönem ort.', 'Ölçüm sayısı', 'Haftalık eğilim'],
        for (final x in _stats)
          [x.metric.label, '${TrFormat.num(x.current, decimals: x.metric.decimals)} ${x.metric.unit}', '${TrFormat.num(x.previous, decimals: x.metric.decimals)} ${x.metric.unit}', '${x.count} / ${x.prevCount}', x.slope == null ? '—' : TrFormat.num(x.slope! * 7, decimals: 2)],
      ]),
      if (_labs.isNotEmpty)
        PdfSection('Tahlil eğilimleri', bullets: [for (final e in _labs.entries) '${LabCatalog.byKey(e.key)?.name ?? e.value.first.testName}: ${e.value.map((x) => '${TrFormat.date(x.reportDate)}: ${TrFormat.num(x.value, decimals: 2)}').join(' → ')}']),
      PdfSection('Yaşam tarzı', bullets: [
        if (_adherence != null) 'İlaç uyumu: %${(_adherence! * 100).round()}',
        if (_avgSleep != null) 'Ortalama uyku: ${TrFormat.duration(_avgSleep!.round())}',
        if (_avgMood != null) 'Ortalama duygu durumu: ${TrFormat.num(_avgMood)}/5',
        'Antrenman: $_workoutCount',
      ]),
      if (_ai != null) PdfSection('AI açıklaması (bilgilendirme amaçlı)', paragraphs: _ai!.replaceAll('**', '').split('\n').where((l) => l.trim().isNotEmpty).toList()),
      PdfSection('Not', paragraphs: ['Eğilimler kaydedilen ölçümlere dayanır; eksik veri ve farklı ölçüm koşulları sonuçları etkileyebilir. Birlikte değişen değerler arasında neden-sonuç ilişkisi varsayılmamalıdır.']),
    ]);
    await s.files.share(f.path, text: 'Sağlık gelişim raporum');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ModuleScaffold(
      title: 'Sağlık Gelişim ve Analiz',
      subtitle: 'Longitudinal Health Intelligence',
      icon: Icons.insights_rounded,
      color: CategoryColors.ai,
      actions: [IconButton(tooltip: 'PDF rapor', onPressed: _loading ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_rounded))],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: SegmentedButton<int>(
            segments: const [ButtonSegment(value: 7, label: Text('Hafta')), ButtonSegment(value: 30, label: Text('Ay')), ButtonSegment(value: 90, label: Text('3 Ay')), ButtonSegment(value: 365, label: Text('Yıl'))],
            selected: {_days},
            onSelectionChanged: (v) {
              setState(() => _days = v.first);
              _load();
            },
          ),
        ),
        const SizedBox(height: 12),
        if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
        if (!_loading) ...[
          if (_stats.isEmpty && _labs.isEmpty) const EmptyState(icon: Icons.insights_outlined, title: 'Analiz için yeterli veri yok', message: 'Ölçüm, tahlil ve günlük kayıtlar ekledikçe eğilimler burada oluşur.'),
          for (final s in _stats) _statCard(s),
          if (_labs.isNotEmpty) const SectionTitle('Tahlil eğilimleri', icon: Icons.science_rounded),
          for (final e in _labs.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(LabCatalog.byKey(e.key)?.name ?? e.value.first.testName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TrendChart(
                    series: [ChartSeries(name: 'Değer', points: [for (final x in e.value) if (x.value != null && x.reportDate != null) SeriesPoint(x.reportDate!, x.value!)], color: AppColors.purple)],
                    refLow: e.value.last.refLow,
                    refHigh: e.value.last.refHigh,
                    unit: e.value.last.unit ?? '',
                    decimals: 2,
                    height: 160,
                  ),
                ]),
              ),
            ),
          const SectionTitle('Tedavi süreçleri ve yaşam tarzı', icon: Icons.medication_rounded),
          ResponsiveGrid(minItemWidth: 170, children: [
            MetricTile(icon: Icons.medication_rounded, label: 'İlaç uyumu', value: _adherence == null ? '—' : '%${(_adherence! * 100).round()}', color: AppColors.danger, caption: _adherence == null ? 'Planlı doz yok' : _periodName()),
            MetricTile(icon: Icons.bedtime_rounded, label: 'Ortalama uyku', value: _avgSleep == null ? '—' : TrFormat.duration(_avgSleep!.round()), color: AppColors.navy3, caption: '$_sleepNights gece'),
            MetricTile(icon: Icons.mood_rounded, label: 'Duygu ortalaması', value: _avgMood == null ? '—' : TrFormat.num(_avgMood), unit: '/5', color: AppColors.orange, caption: '$_moodCount kayıt'),
            MetricTile(icon: Icons.fitness_center_rounded, label: 'Antrenman', value: '$_workoutCount', color: AppColors.success, caption: _periodName()),
          ]),
          const SizedBox(height: 8),
          for (final m in _meds.where((m) => m.startDate != null))
            ListTile(
              dense: true,
              leading: Icon(m.active ? Icons.play_circle_rounded : Icons.stop_circle_rounded, color: m.active ? AppColors.success : Colors.grey),
              title: Text(m.name),
              subtitle: Text('Başlangıç ${TrFormat.date(m.startDate)}${m.endDate != null ? ' • Bitiş ${TrFormat.date(m.endDate)}' : ''}'),
            ),
          const SizedBox(height: 12),
          const InfoBanner('Eğilimler yalnızca kaydettiğiniz ölçümlere dayanır. Az ölçüm, farklı saat/koşullarda ölçüm ve eksik günler sonucu etkileyebilir. Aynı dönemde birlikte değişen iki değer arasında neden-sonuç ilişkisi olduğu varsayılmamalıdır.',
              kind: BannerKind.warning, title: 'Yorumlama uyarısı'),
          const SizedBox(height: 12),
          if (_ai != null) AiAnswerCard(text: _ai!, provider: _aiProv, title: 'Eğilim açıklaması'),
          if (_err != null) InfoBanner(_err!, kind: BannerKind.warning),
          FilledButton.icon(onPressed: _busy || (_stats.isEmpty && _labs.isEmpty) ? null : _explain, icon: const Icon(Icons.auto_awesome_rounded), label: Text(_busy ? 'Hazırlanıyor…' : 'AI ile eğilimleri açıkla')),
          Text('Önceki dönem: aynı uzunluktaki bir önceki zaman aralığı.', style: t.textTheme.bodySmall),
        ],
      ]),
    );
  }

  Widget _statCard(PeriodStat s) {
    final t = Theme.of(context);
    final diff = s.current != null && s.previous != null ? s.current! - s.previous! : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(s.metric.icon, color: s.metric.color),
            const SizedBox(width: 8),
            Expanded(child: Text(s.metric.label, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            if (diff != null)
              StatusChip('${diff >= 0 ? '+' : ''}${TrFormat.num(diff, decimals: s.metric.decimals)} ${s.metric.unit} önceki döneme göre', color: AppColors.info, icon: diff >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded),
          ]),
          const SizedBox(height: 4),
          Text('Ortalama ${TrFormat.num(s.current, decimals: s.metric.decimals)} ${s.metric.unit} • ${s.count} ölçüm${s.count < 3 ? ' (eğilim için yetersiz)' : ''}${s.contexts.isNotEmpty ? ' • koşullar: ${s.contexts.join(', ')}' : ''}', style: t.textTheme.bodySmall),
          const SizedBox(height: 8),
          TrendChart(
            series: [
              ChartSeries(name: s.metric.dual ? 'Sistolik' : s.metric.label, points: [for (final x in s.points) SeriesPoint(x.at, x.value)], color: s.metric.color),
              if (s.metric.dual) ChartSeries(name: 'Diyastolik', points: [for (final x in s.points) if (x.value2 != null) SeriesPoint(x.at, x.value2!)], color: AppColors.info),
            ],
            unit: s.metric.unit,
            decimals: s.metric.decimals,
            height: 160,
          ),
        ]),
      ),
    );
  }
}
