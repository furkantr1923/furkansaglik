import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';

/// Advanced Sleep Intelligence — uyku günlüğü, düzen analizi ve grafikler. Uyku hastalığı teşhisi koymaz.
class SleepScreen extends StatefulWidget {
  const SleepScreen({super.key});
  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  List<SleepLog> _logs = [];
  int _range = 7;
  int _v = -1;
  String? _ai, _aiProv, _err;
  bool _busy = false;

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
    final l = await context.repo.sleepLogs(since: DateTime.now().subtract(const Duration(days: 90)));
    if (mounted) setState(() => _logs = l);
  }

  /// Yatış saatini gece yarısına göre dakika cinsinden (22:30 → -90, 00:30 → 30).
  static double bedMinutes(DateTime bed) {
    final m = bed.hour * 60 + bed.minute;
    return m > 12 * 60 ? (m - 24 * 60).toDouble() : m.toDouble();
  }

  static double std(List<double> xs) {
    if (xs.length < 2) return 0;
    final m = xs.reduce((a, b) => a + b) / xs.length;
    return math.sqrt(xs.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / (xs.length - 1));
  }

  Future<void> _add([SleepLog? existing]) async {
    final now = DateTime.now();
    var bed = existing?.bedTime ?? DateTime(now.year, now.month, now.day - 1, 23, 0);
    var wake = existing?.wakeTime ?? DateTime(now.year, now.month, now.day, 7, 0);
    var quality = (existing?.quality ?? 3).toDouble();
    var awake = (existing?.awakenings ?? 0).toDouble();
    var rested = (existing?.rested ?? 1) == 1;
    final note = TextEditingController(text: existing?.note);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Uyku kaydı' : 'Uyku kaydını düzenle'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DateTimeField(label: 'Yatış', value: bed, onChanged: (d) => setS(() => bed = d)),
                const SizedBox(height: 10),
                DateTimeField(label: 'Uyanış', value: wake, onChanged: (d) => setS(() => wake = d)),
                const SizedBox(height: 6),
                Text(wake.isAfter(bed) ? 'Süre: ${TrFormat.duration(wake.difference(bed).inMinutes)}' : 'Uyanış yatıştan sonra olmalı', style: TextStyle(color: wake.isAfter(bed) ? null : AppColors.danger)),
                const SizedBox(height: 10),
                LabeledSlider(label: 'Uyku kalitesi (kendi değerlendirmeniz)', value: quality, min: 1, max: 5, divisions: 4, onChanged: (v) => setS(() => quality = v), lowLabel: 'Çok kötü', highLabel: 'Çok iyi'),
                LabeledSlider(label: 'Gece uyanma sayısı', value: awake, min: 0, max: 10, divisions: 10, onChanged: (v) => setS(() => awake = v)),
                SwitchListTile(contentPadding: EdgeInsets.zero, value: rested, onChanged: (v) => setS(() => rested = v), title: const Text('Dinlenmiş uyandım')),
                TextField(controller: note, decoration: const InputDecoration(labelText: 'Not (kafein, ekran, stres…)')),
              ]),
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(onPressed: () async {
                await context.repo.deleteSleep(existing.id!);
                if (ctx.mounted) Navigator.pop(ctx, true);
              }, child: const Text('Sil', style: TextStyle(color: AppColors.danger))),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
            FilledButton(onPressed: wake.isAfter(bed) && wake.difference(bed).inHours < 24 ? () => Navigator.pop(ctx, true) : null, child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (existing == null || await context.repo.sleepLogs().then((l) => l.any((x) => x.id == existing.id))) {
      await context.repo.saveSleep(SleepLog(id: existing?.id, date: DateTime(wake.year, wake.month, wake.day), bedTime: bed, wakeTime: wake, quality: quality.round(), awakenings: awake.round(), rested: rested ? 1 : 0, note: note.text.trim().isEmpty ? null : note.text.trim()));
    }
    if (mounted) context.read<AppState>().touch();
  }

  Future<void> _aiTips() async {
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final s = context.services;
      final last = _logs.length > 14 ? _logs.sublist(_logs.length - 14) : _logs;
      final lines = last.map((l) => '${TrFormat.date(l.date)}: yatış ${TrFormat.time(l.bedTime)}, uyanış ${TrFormat.time(l.wakeTime)}, ${TrFormat.duration(l.durationMin)}, kalite ${l.quality}/5, uyanma ${l.awakenings}${l.note != null ? ', not: ${l.note}' : ''}').join('\n');
      final r = await s.healthAi.ask(
        'Uyku kayıtlarıma göre uyku düzenim hakkında kısa bir değerlendirme ve kanıta dayalı uyku hijyeni önerileri ver. Uyku hastalığı TEŞHİSİ koyma; '
        'horlama, nefes durması, gün içi aşırı uyku hali veya uzun süreli uykusuzluk varsa uzmana yönlendir.\n$lines',
        module: 'Uyku',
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

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final from = DateTime.now().subtract(Duration(days: _range));
    final inRange = _logs.where((l) => l.date.isAfter(from)).toList();
    final avgMin = inRange.isEmpty ? 0 : inRange.map((l) => l.durationMin).reduce((a, b) => a + b) / inRange.length;
    final avgQ = inRange.where((l) => l.quality != null).isEmpty ? null : inRange.where((l) => l.quality != null).map((l) => l.quality!).reduce((a, b) => a + b) / inRange.where((l) => l.quality != null).length;
    final bedStd = std(inRange.map((l) => bedMinutes(l.bedTime)).toList());
    final days = [for (var i = _range - 1; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    final hours = [for (final d in days) inRange.where((l) => TrFormat.isoDate(l.date) == TrFormat.isoDate(d)).fold<double>(0, (a, l) => a + l.durationMin / 60)];
    return ModuleScaffold(
      title: 'Uyku Merkezi',
      subtitle: 'Advanced Sleep Intelligence',
      icon: Icons.bedtime_rounded,
      color: AppColors.navy3,
      fab: FloatingActionButton.extended(onPressed: () => _add(), icon: const Icon(Icons.add_rounded), label: const Text('Uyku kaydı')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: SegmentedButton<int>(
            segments: const [ButtonSegment(value: 7, label: Text('Haftalık')), ButtonSegment(value: 30, label: Text('Aylık')), ButtonSegment(value: 90, label: Text('3 ay'))],
            selected: {_range},
            onSelectionChanged: (v) => setState(() => _range = v.first),
          ),
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(minItemWidth: 160, children: [
          MetricTile(icon: Icons.timelapse_rounded, label: 'Ortalama süre', value: inRange.isEmpty ? '—' : TrFormat.duration(avgMin.round()), color: AppColors.navy3, caption: '${inRange.length} gece kayıtlı'),
          MetricTile(icon: Icons.star_rounded, label: 'Ortalama kalite', value: avgQ == null ? '—' : TrFormat.num(avgQ), unit: '/5', color: AppColors.warning),
          MetricTile(icon: Icons.schedule_rounded, label: 'Yatış saati düzeni', value: inRange.length < 3 ? '—' : '±${bedStd.round()} dk', caption: inRange.length < 3 ? 'En az 3 gece gerekli' : (bedStd <= 30 ? 'Düzenli' : bedStd <= 60 ? 'Orta' : 'Düzensiz'), color: AppColors.info),
          MetricTile(icon: Icons.nights_stay_rounded, label: '7 saatin altı', value: '${inRange.where((l) => l.durationMin < 420).length}', unit: 'gece', color: AppColors.orange),
        ]),
        const SizedBox(height: 12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Uyku süresi (saat)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            DailyBarChart(days: days, values: hours, target: 7, unit: 'sa', decimals: 1, color: AppColors.navy3),
            Text('Kesikli çizgi: yetişkinler için önerilen en az 7 saat (CDC/AASM).', style: t.textTheme.bodySmall),
          ]),
        ),
        const SizedBox(height: 12),
        if (_ai != null) AiAnswerCard(text: _ai!, provider: _aiProv, title: 'Uyku ve dinlenme önerileri'),
        if (_err != null) InfoBanner(_err!, kind: BannerKind.warning),
        FilledButton.icon(onPressed: _busy || _logs.isEmpty ? null : _aiTips, icon: const Icon(Icons.auto_awesome_rounded), label: Text(_busy ? 'Hazırlanıyor…' : 'AI destekli yaşam tarzı önerileri')),
        const SectionTitle('Uyku günlüğü'),
        if (_logs.isEmpty) EmptyState(icon: Icons.bedtime_outlined, title: 'Henüz uyku kaydı yok', action: 'Kayıt ekle', onAction: () => _add()),
        for (final l in _logs.reversed.take(40))
          Card(
            child: ListTile(
              onTap: () => _add(l),
              leading: CircleAvatar(backgroundColor: AppColors.navy3.withValues(alpha: 0.12), child: Text('${l.quality ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w800))),
              title: Text('${TrFormat.date(l.date)} • ${TrFormat.duration(l.durationMin)}'),
              subtitle: Text('${TrFormat.time(l.bedTime)} → ${TrFormat.time(l.wakeTime)} • ${l.awakenings ?? 0} uyanma${l.rested == 1 ? ' • dinlenmiş' : ''}${l.note != null ? ' • ${l.note}' : ''}'),
            ),
          ),
        const SectionTitle('Kanıta dayalı uyku hijyeni'),
        const AppCard(
          child: Text('• Her gün (hafta sonu dahil) aynı saatlerde yatıp kalkın.\n• Yatmadan önceki saatlerde kafein, alkol ve ağır yemekten kaçının.\n'
              '• Yatak odasını karanlık, sessiz ve serin tutun; yatmadan önce ekran kullanımını azaltın.\n• Gün içinde düzenli fiziksel aktivite yapın, gün ışığı alın.\n'
              '• 20 dakikada uyuyamazsanız kalkıp sakin bir aktivite yapın, uykunuz gelince dönün.'),
        ),
        const DisclaimerText(text: 'Uygulama uyku bozukluğu teşhisi koymaz. Yüksek sesli horlama, uykuda nefes durması, gün içi aşırı uyku hali veya 3 aydan uzun süren uykusuzlukta bir uzmana başvurun. Kaynak: CDC — Sleep, NHS — Insomnia.'),
      ]),
    );
  }
}
