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
import '../registry.dart';
import 'coach_logic.dart';

/// Furkan Health Coach — günlük görevler, hedefler, rozetler, seviyeler, AI önerileri ve gelişim simülasyonu.
/// Suçluluk hissettiren veya yanıltıcı "sağlık puanı" yoktur.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});
  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  CoachSnapshot? _snap;
  List<Goal> _goals = [];
  Map<DateTime, int> _history = {};
  int _v = -1;
  String? _ai, _aiProv, _aiErr;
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
    final repo = context.repo;
    final s = await CoachLogic(repo).snapshot(context.read<AppState>().profile);
    final g = await repo.goals();
    final h = await repo.taskCountsSince(DateTime.now().subtract(const Duration(days: 29)));
    if (mounted) {
      setState(() {
      _snap = s;
      _goals = g;
      _history = h;
    });
    }
  }

  Future<double?> _current(Goal g) async {
    final m = await context.repo.latest(g.type);
    return m?.value;
  }

  @override
  Widget build(BuildContext context) {
    final s = _snap;
    final t = Theme.of(context);
    return ModuleScaffold(
      title: 'Furkan Sağlık Koçu',
      subtitle: 'Hedefler, görevler ve rozetler',
      icon: Icons.emoji_events_rounded,
      color: CategoryColors.lifestyle,
      fab: FloatingActionButton.extended(onPressed: _addGoal, icon: const Icon(Icons.flag_rounded), label: const Text('Hedef ekle')),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GradientHeader(
                title: 'Seviye ${s.level} • ${s.levelName}',
                subtitle: '${s.xp} deneyim puanı • Son 7 günde ${s.activeDays7} aktif gün\nHer küçük adım önemlidir. Kaçırılan günler cezalandırılmaz.',
                icon: Icons.military_tech_rounded,
                trailing: RingProgress(value: s.levelProgress, size: 64, color: AppColors.turquoiseLight, center: Text('%${(s.levelProgress * 100).round()}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
              ),
              const SectionTitle('Bugünkü görevler', icon: Icons.checklist_rounded),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (final tk in s.tasks)
                    ListTile(
                      leading: Icon(tk.icon, color: tk.color),
                      title: Text(tk.title),
                      subtitle: Text([if (tk.detail != null) tk.detail!, if (tk.auto) 'kayıtlardan otomatik'].join(' • ')),
                      trailing: tk.auto
                          ? Icon(tk.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: tk.done ? AppColors.success : null)
                          : Checkbox(value: tk.done, onChanged: (v) async {
                              await context.repo.setTaskDone(DateTime.now(), tk.key, v ?? false);
                              if (mounted) context.read<AppState>().touch();
                            }),
                      onTap: tk.module == null ? null : () => ModuleRegistry.open(context, tk.module!),
                    ),
                ]),
              ),
              const SectionTitle('Son 30 gün', icon: Icons.calendar_month_rounded),
              AppCard(child: _heatmap()),
              const SectionTitle('Kişisel hedefler', icon: Icons.flag_rounded),
              if (_goals.isEmpty) const Text('Henüz ölçülebilir hedef yok. Ör. "Kiloyu 78 kg\'a indirmek" veya "Günlük 8000 adım".'),
              for (final g in _goals)
                FutureBuilder<double?>(
                  future: _current(g),
                  builder: (c, snap) {
                    final cur = snap.data;
                    double? progress;
                    if (cur != null && g.target != null && g.startValue != null && g.startValue != g.target) {
                      progress = ((cur - g.startValue!) / (g.target! - g.startValue!)).clamp(0, 1).toDouble();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(g.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                            if (progress != null && progress >= 1) const StatusChip('Ulaşıldı 🎉', color: AppColors.success),
                            IconButton(icon: const Icon(Icons.delete_outline_rounded, size: 20), onPressed: () async {
                              await context.repo.deleteGoal(g.id!);
                              _load();
                            }),
                          ]),
                          Text('Başlangıç ${TrFormat.num(g.startValue)} ${g.unit ?? ''} → Hedef ${TrFormat.num(g.target)} ${g.unit ?? ''} • Şu an ${TrFormat.num(cur)} ${g.unit ?? ''}${g.dueDate != null ? ' • Hedef tarih ${TrFormat.date(g.dueDate)}' : ''}'),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: progress ?? 0, minHeight: 8, borderRadius: BorderRadius.circular(8)),
                        ]),
                      ),
                    );
                  },
                ),
              const SectionTitle('Rozetler', icon: Icons.workspace_premium_rounded),
              ResponsiveGrid(minItemWidth: 150, children: [
                for (final b in CoachLogic.badges)
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Opacity(
                      opacity: s.badges.containsKey(b.key) ? 1 : 0.35,
                      child: Column(children: [
                        Icon(b.icon, color: b.color, size: 34),
                        const SizedBox(height: 6),
                        Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(s.badges.containsKey(b.key) ? TrFormat.date(s.badges[b.key]) : b.description, textAlign: TextAlign.center, style: t.textTheme.bodySmall),
                      ]),
                    ),
                  ),
              ]),
              const SectionTitle('Gelişim simülasyonu', icon: Icons.timeline_rounded),
              const WeightSimulation(),
              const SectionTitle('AI destekli koç önerileri', icon: Icons.auto_awesome_rounded),
              if (_ai != null) AiAnswerCard(text: _ai!, provider: _aiProv, title: 'Haftalık koç değerlendirmesi'),
              if (_aiErr != null) InfoBanner(_aiErr!, kind: BannerKind.warning),
              FilledButton.icon(onPressed: _busy ? null : _coachAi, icon: const Icon(Icons.auto_awesome_rounded), label: Text(_busy ? 'Hazırlanıyor…' : 'Haftalık değerlendirme ve hedef önerisi')),
            ]),
    );
  }

  Widget _heatmap() {
    final days = [for (var i = 29; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    final t = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 5, runSpacing: 5, children: [
        for (final d in days)
          Builder(builder: (_) {
            final key = _history.keys.where((k) => k.year == d.year && k.month == d.month && k.day == d.day);
            final c = key.isEmpty ? 0 : _history[key.first]!;
            return Tooltip(
              message: '${TrFormat.date(d)}: $c görev',
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(color: c == 0 ? t.colorScheme.surfaceContainerHighest : AppColors.success.withValues(alpha: math.min(1, 0.25 + c * 0.15)), borderRadius: BorderRadius.circular(6)),
              ),
            );
          }),
      ]),
      const SizedBox(height: 8),
      Text('Koyu yeşil, o gün daha çok görev tamamlandığını gösterir.', style: t.textTheme.bodySmall),
    ]);
  }

  Future<void> _addGoal() async {
    const types = {'weight': ('Kilo', 'kg'), 'waist': ('Bel çevresi', 'cm'), 'steps': ('Günlük adım', 'adım'), 'bp': ('Sistolik tansiyon', 'mmHg'), 'glucose': ('Açlık kan şekeri', 'mg/dL'), 'pulse': ('Dinlenik nabız', 'atım/dk')};
    var type = 'weight';
    final target = TextEditingController();
    DateTime? due;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Ölçülebilir hedef'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(initialValue: type, decoration: const InputDecoration(labelText: 'Ölçüm'), items: [for (final e in types.entries) DropdownMenuItem(value: e.key, child: Text(e.value.$1))], onChanged: (v) => setS(() => type = v!)),
              const SizedBox(height: 8),
              NumberField(controller: target, label: 'Hedef değer', unit: types[type]!.$2),
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.event_rounded), title: Text(due == null ? 'Hedef tarih (isteğe bağlı)' : TrFormat.date(due)), onTap: () async {
                final d = await pickDate(ctx, initial: DateTime.now().add(const Duration(days: 90)));
                if (d != null) setS(() => due = d);
              }),
              const Text('Gerçekçi ve kademeli hedefler önerilir (ör. haftada en fazla 0,5–1 kg kilo değişimi).', style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle'))],
        ),
      ),
    );
    final tv = TrFormat.parseNum(target.text);
    if (ok != true || tv == null || !mounted) return;
    final cur = (await context.repo.latest(type))?.value;
    await context.repo.saveGoal(Goal(type: type, title: '${types[type]!.$1}: ${TrFormat.num(tv)} ${types[type]!.$2}', target: tv, unit: types[type]!.$2, startValue: cur, startDate: DateTime.now(), dueDate: due));
    if (cur == null && mounted) toast(context, 'İlerleme için önce bir ${types[type]!.$1.toLowerCase()} ölçümü kaydedin.');
    _load();
  }

  Future<void> _coachAi() async {
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _aiErr = null;
    });
    try {
      final s = context.services;
      final snap = _snap!;
      final r = await s.healthAi.ask(
        'Sağlık koçum olarak son haftamı değerlendir. Son 7 günde ${snap.activeDays7} aktif gün var. Bugünkü görevler: ${snap.tasks.map((t) => '${t.title} (${t.done ? 'tamam' : 'bekliyor'})').join(', ')}. '
        'Hedeflerim: ${_goals.map((g) => g.title).join(', ')}${s.state.profile?.goals.isNotEmpty == true ? ', ${s.state.profile!.goals.join(', ')}' : ''}. '
        'Motive edici ama suçlamayan bir dille, 3 küçük ve ölçülebilir hedef öner. Aşırı kısıtlayıcı öneriler verme.',
        module: 'Sağlık koçu',
        includeHistory: s.state.aiShareHistory,
      );
      setState(() {
        _ai = r.text;
        _aiProv = r.provider;
      });
    } on AiException catch (e) {
      setState(() => _aiErr = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Kilo değişim simülasyonu — güvenli sınırlar içinde, yaklaşık enerji dengesi modeli.
class WeightSimulation extends StatefulWidget {
  const WeightSimulation({super.key});
  @override
  State<WeightSimulation> createState() => _WeightSimulationState();
}

class _WeightSimulationState extends State<WeightSimulation> {
  double _delta = -300; // günlük enerji farkı (kcal)
  double? _weight;

  @override
  void initState() {
    super.initState();
    context.repo.latest('weight').then((m) {
      if (mounted) setState(() => _weight = m?.value ?? 75);
    });
  }

  @override
  Widget build(BuildContext context) {
    final w0 = _weight ?? 75;
    // ~7700 kcal ≈ 1 kg (basitleştirilmiş); metabolik uyum nedeniyle gerçek değişim genellikle daha yavaştır.
    final pts = <SeriesPoint>[];
    var w = w0;
    final now = DateTime.now();
    for (var week = 0; week <= 12; week++) {
      pts.add(SeriesPoint(now.add(Duration(days: week * 7)), w));
      final adapt = 1 - week * 0.02; // kademeli uyum
      w += _delta * 7 / 7700 * adapt;
    }
    final perWeek = _delta * 7 / 7700;
    final unsafe = perWeek < -1 || perWeek > 0.5;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Günlük enerji farkı: ${_delta > 0 ? '+' : ''}${_delta.round()} kcal → haftada yaklaşık ${TrFormat.num(perWeek, decimals: 2)} kg'),
        Slider(value: _delta, min: -1000, max: 500, divisions: 30, onChanged: (v) => setState(() => _delta = v)),
        TrendChart(series: [ChartSeries(name: 'Tahmini kilo', points: pts, color: AppColors.turquoise, dashed: true)], unit: 'kg', height: 170, showDots: false),
        if (unsafe) const InfoBanner('Bu hız genel önerilerin dışında. Haftada 0,5–1 kg\'dan hızlı kilo kaybı veya çok düşük kalorili diyetler hekim/diyetisyen gözetimi gerektirir.', kind: BannerKind.warning),
        const Text('Basitleştirilmiş bir eğitim modelidir (≈7700 kcal ≈ 1 kg, kademeli metabolik uyum). Gerçek sonuçlar kişiden kişiye değişir.', style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}
