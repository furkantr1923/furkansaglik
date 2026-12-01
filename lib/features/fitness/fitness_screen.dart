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
import '../../data/exercises.dart';

/// Advanced Fitness AI — egzersiz kütüphanesi, set/tekrar/ağırlık, kardiyo, planlar, performans grafikleri, hedefler.
class FitnessScreen extends StatefulWidget {
  const FitnessScreen({super.key});
  @override
  State<FitnessScreen> createState() => _FitnessScreenState();
}

class _FitnessScreenState extends State<FitnessScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this);
  List<Workout> _workouts = [];
  List<Map<String, dynamic>> _plans = [];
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
    final w = await context.repo.workouts(since: DateTime.now().subtract(const Duration(days: 365)));
    final p = await context.repo.plans('fitness');
    if (mounted) {
      setState(() {
      _workouts = w;
      _plans = p;
    });
    }
  }

  Future<void> _new({List<(String, int, int)>? template, String? title}) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => WorkoutEditor(template: template, title: title)));
    if (ok == true && mounted) context.read<AppState>().touch();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Fitness ve Spor Merkezi',
      subtitle: 'Advanced Fitness AI',
      icon: Icons.fitness_center_rounded,
      color: CategoryColors.lifestyle,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, isScrollable: true, tabAlignment: TabAlignment.start, tabs: const [Tab(text: 'Antrenmanlar'), Tab(text: 'Performans'), Tab(text: 'Planlar'), Tab(text: 'Kütüphane')]),
      fab: FloatingActionButton.extended(onPressed: () => _new(), icon: const Icon(Icons.add_rounded), label: const Text('Antrenman kaydet')),
      body: TabBarView(controller: _tabs, children: [_list(), _perf(), _plansTab(), _library()]),
    );
  }

  Widget _list() {
    final week = _workouts.where((w) => DateTime.now().difference(w.date).inDays < 7).toList();
    final weekMin = week.fold<double>(0, (a, w) => a + (w.durationMin ?? 0));
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      AppCard(
        child: Row(children: [
          RingProgress(value: weekMin / 150, center: Text('${weekMin.round()}\ndk', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Bu hafta', style: t.textTheme.titleMedium),
              Text('${week.length} antrenman • ${weekMin.round()} dakika'),
              const SizedBox(height: 4),
              Text('DSÖ yetişkinler için haftada en az 150–300 dakika orta yoğunlukta aerobik aktivite ve haftada 2+ gün kas güçlendirme önerir.', style: t.textTheme.bodySmall),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      if (_workouts.isEmpty) EmptyState(icon: Icons.fitness_center_rounded, title: 'Henüz antrenman yok', action: 'İlk antrenmanı kaydet', onAction: () => _new()),
      for (final w in _workouts.take(50))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            onTap: () async {
              final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => WorkoutEditor(existing: w)));
              if (ok == true && mounted) context.read<AppState>().touch();
            },
            child: Row(children: [
              CircleAvatar(backgroundColor: AppColors.success.withValues(alpha: 0.14), child: Icon(_icon(w.type), color: AppColors.success)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(w.title ?? ExerciseDb.cardioTypes[w.type] ?? 'Kuvvet antrenmanı', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text([TrFormat.dateTime(w.date), if (w.durationMin != null) '${w.durationMin!.round()} dk', if (w.distanceKm != null) '${TrFormat.num(w.distanceKm)} km', if (w.sets.isNotEmpty) '${w.sets.length} set', if (w.kcal != null) '~${w.kcal!.round()} kcal'].join(' • ')),
                ]),
              ),
              if (w.rpe != null) StatusChip('RPE ${w.rpe}'),
            ]),
          ),
        ),
    ]);
  }

  IconData _icon(String t) => switch (t) {
        'run' => Icons.directions_run_rounded,
        'walk' => Icons.directions_walk_rounded,
        'swim' => Icons.pool_rounded,
        'cycle' => Icons.directions_bike_rounded,
        'mobility' => Icons.self_improvement_rounded,
        'rest' => Icons.spa_rounded,
        'cardio' => Icons.monitor_heart_rounded,
        _ => Icons.fitness_center_rounded,
      };

  Widget _perf() {
    final now = DateTime.now();
    final weeks = [for (var i = 11; i >= 0; i--) DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1 + i * 7))];
    final mins = [for (final w0 in weeks) _workouts.where((w) => !w.date.isBefore(w0) && w.date.isBefore(w0.add(const Duration(days: 7)))).fold<double>(0, (a, w) => a + (w.durationMin ?? 0))];
    // Egzersiz bazında tahmini 1TM
    final byEx = <String, List<SeriesPoint>>{};
    for (final w in _workouts) {
      for (final s in w.sets) {
        final e = s.estimated1Rm;
        if (e == null) continue;
        byEx.putIfAbsent(s.exerciseKey, () => []).add(SeriesPoint(w.date, e));
      }
    }
    final runs = [for (final w in _workouts.where((w) => w.type == 'run' && w.distanceKm != null && w.durationMin != null && w.distanceKm! > 0)) SeriesPoint(w.date, w.durationMin! / w.distanceKm!)];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Haftalık aktif dakika (12 hafta)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          DailyBarChart(days: weeks, values: mins, target: 150, unit: 'dk', color: AppColors.success),
        ]),
      ),
      if (runs.length >= 2) ...[
        const SizedBox(height: 12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Koşu temposu (dk/km — düşük daha hızlı)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TrendChart(series: [ChartSeries(name: 'Tempo', points: runs.reversed.toList(), color: AppColors.info)], unit: 'dk/km', decimals: 2),
          ]),
        ),
      ],
      const SectionTitle('Kuvvet gelişimi (tahmini 1 tekrar maksimum, Epley)'),
      if (byEx.isEmpty) const Text('Set/tekrar/ağırlık kaydettikçe kuvvet grafikleri oluşur.'),
      for (final e in byEx.entries.where((e) => e.value.length >= 2))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ExerciseDb.byKey(e.key)?.name ?? e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              TrendChart(series: [ChartSeries(name: '1TM', points: e.value.reversed.toList(), color: AppColors.orange)], unit: 'kg', height: 170),
            ]),
          ),
        ),
    ]);
  }

  Widget _plansTab() {
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      FilledButton.icon(onPressed: _aiPlan, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('AI ile kişisel plan oluştur')),
      const SizedBox(height: 6),
      Text('Plan; hedeflerinizi, aktivite düzeyinizi ve kayıtlı sağlık kısıtlamalarınızı (kronik hastalık, ameliyat, sakatlık notları) dikkate alır.', style: t.textTheme.bodySmall),
      const SectionTitle('Hazır programlar'),
      for (final e in ExerciseDb.templates.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(e.value.map((x) => '${ExerciseDb.byKey(x.$1)?.name} ${x.$2}×${x.$3}').join(' • '), style: t.textTheme.bodySmall),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _new(template: e.value, title: e.key), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Bu programla başla'))),
            ]),
          ),
        ),
      if (_plans.isNotEmpty) const SectionTitle('Kayıtlı AI planları'),
      for (final p in _plans)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ExpansionTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(p['title'] as String),
            subtitle: Text(TrFormat.date(DateTime.parse(p['created_at'] as String))),
            children: [
              Padding(padding: const EdgeInsets.all(12), child: RichMarkdown((p['content'] as Map)['text'] as String? ?? '')),
              TextButton.icon(onPressed: () async {
                await context.repo.deletePlan(p['id'] as int);
                _load();
              }, icon: const Icon(Icons.delete_outline_rounded), label: const Text('Planı sil')),
            ],
          ),
        ),
    ]);
  }

  Future<void> _aiPlan() async {
    if (!await ensureAiConsent(context)) return;
    final goal = TextEditingController(), days = TextEditingController(text: '3'), restr = TextEditingController();
    String place = 'Ev';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Kişisel antrenman planı'),
          content: SizedBox(
            width: 460,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: goal, decoration: const InputDecoration(labelText: 'Hedef (ör. kondisyon, kilo verme, kuvvet)')),
              const SizedBox(height: 8),
              NumberField(controller: days, label: 'Haftada kaç gün?', decimal: false),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [for (final p in ['Ev', 'Spor salonu', 'Açık hava']) ChoiceChip(label: Text(p), selected: place == p, onSelected: (_) => setS(() => place = p))]),
              const SizedBox(height: 8),
              TextField(controller: restr, decoration: const InputDecoration(labelText: 'Sakatlık / kısıtlama (ör. sol diz ağrısı)')),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Oluştur'))],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    showDialog(context: context, barrierDismissible: false, builder: (_) => const AlertDialog(content: BusyOverlay(message: 'Plan hazırlanıyor…')));
    try {
      final s = context.services;
      final surg = (await s.repo.conditions('ameliyat')).map((c) => c.name).join(', ');
      final r = await s.healthAi.ask(
        'Bana haftada ${days.text} gün, $place ortamında uygulanabilir 4 haftalık bir antrenman planı hazırla. Hedef: ${goal.text}. '
        'Kısıtlamalar: ${restr.text.isEmpty ? 'belirtilmedi' : restr.text}. Geçirilmiş ameliyatlar: ${surg.isEmpty ? 'yok' : surg}. '
        'Her gün için ısınma, ana bölüm (egzersiz, set×tekrar, dinlenme), soğuma yaz; haftalık kademeli artışı açıkla. Kısıtlamalara uygun olmayan egzersizleri çıkar, '
        'ağrı/göğüs ağrısı/baş dönmesinde durma uyarısı ekle. Kronik hastalığım varsa başlamadan hekim onayı öner.',
        module: 'Fitness planı',
        includeHistory: s.state.aiShareHistory,
      );
      await s.repo.savePlan('fitness', 'AI planı — ${goal.text.isEmpty ? 'genel' : goal.text} (${TrFormat.date(DateTime.now())})', {'text': r.text, 'provider': r.provider}, r.provider);
      if (!mounted) return;
      Navigator.pop(context);
      _load();
      showDialog(context: context, builder: (c) => AlertDialog(content: SizedBox(width: 640, child: SingleChildScrollView(child: AiAnswerCard(text: r.text, provider: r.provider, title: 'Antrenman planınız'))), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat'))]));
    } on AiException catch (e) {
      if (mounted) {
        Navigator.pop(context);
        toast(context, e.userMessage, error: true);
      }
    }
  }

  Widget _library() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
      for (final g in ExerciseDb.groups) ...[
        SectionTitle(g),
        for (final e in ExerciseDb.all.where((e) => e.group == g))
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.sports_gymnastics_rounded, color: AppColors.success),
              title: Text(e.name),
              subtitle: Text('${e.type} • ${e.equipment}'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.howTo),
                if (e.caution != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('⚠ ${e.caution}', style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600))),
              ],
            ),
          ),
      ],
    ]);
  }
}

/// Antrenman kayıt/düzenleme ekranı.
class WorkoutEditor extends StatefulWidget {
  const WorkoutEditor({super.key, this.existing, this.template, this.title});
  final Workout? existing;
  final List<(String, int, int)>? template;
  final String? title;
  @override
  State<WorkoutEditor> createState() => _WorkoutEditorState();
}

class _WorkoutEditorState extends State<WorkoutEditor> {
  late String _type = widget.existing?.type ?? 'strength';
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late final _title = TextEditingController(text: widget.existing?.title ?? widget.title);
  late final _dur = TextEditingController(text: widget.existing?.durationMin == null ? '' : TrFormat.num(widget.existing!.durationMin, decimals: 0));
  late final _dist = TextEditingController(text: widget.existing?.distanceKm == null ? '' : TrFormat.num(widget.existing!.distanceKm));
  late final _note = TextEditingController(text: widget.existing?.note);
  late double _rpe = (widget.existing?.rpe ?? 5).toDouble();
  late final List<WorkoutSet> _sets = [
    ...?widget.existing?.sets,
    if (widget.template != null)
      for (final t in widget.template!)
        for (var i = 1; i <= t.$2; i++) WorkoutSet(exerciseKey: t.$1, setNo: i, reps: t.$3),
  ];

  Future<void> _save() async {
    final s = context.services;
    final dur = TrFormat.parseNum(_dur.text);
    final weight = (await s.repo.latest('weight'))?.value ?? 70;
    double? kcal;
    if (dur != null) {
      final met = switch (_type) {
        'run' => 9.0,
        'walk' => 4.3,
        'swim' => 6.0,
        'cycle' => 7.0,
        'cardio' => 6.0,
        'mobility' => 2.5,
        'rest' => 1.3,
        _ => 5.0,
      };
      kcal = ExerciseDb.kcal(met * (0.6 + _rpe / 12.5), weight, dur);
    }
    await s.repo.saveWorkout(Workout(
      id: widget.existing?.id,
      date: _date,
      type: _type,
      title: _title.text.trim().isEmpty ? null : _title.text.trim(),
      durationMin: dur,
      distanceKm: TrFormat.parseNum(_dist.text),
      kcal: kcal,
      rpe: _rpe.round(),
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      sets: _type == 'strength' ? _sets : [],
    ));
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final types = {'strength': 'Kuvvet', ...ExerciseDb.cardioTypes};
    return ModuleScaffold(
      title: widget.existing == null ? 'Antrenman kaydet' : 'Antrenmanı düzenle',
      icon: Icons.fitness_center_rounded,
      color: CategoryColors.lifestyle,
      actions: [
        if (widget.existing != null)
          IconButton(onPressed: () async {
            await context.repo.deleteWorkout(widget.existing!.id!);
            if (mounted) Navigator.pop(context, true);
          }, icon: const Icon(Icons.delete_outline_rounded)),
      ],
      fab: FloatingActionButton.extended(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Kaydet')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [for (final e in types.entries) ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) => setState(() => _type = e.key))]),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Başlık (isteğe bağlı)')),
        const SizedBox(height: 12),
        DateTimeField(value: _date, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: NumberField(controller: _dur, label: 'Süre', unit: 'dk', decimal: false)),
          if (['run', 'walk', 'swim', 'cycle'].contains(_type)) ...[const SizedBox(width: 12), Expanded(child: NumberField(controller: _dist, label: 'Mesafe', unit: 'km'))],
        ]),
        const SizedBox(height: 12),
        LabeledSlider(label: 'Algılanan zorluk (RPE 1–10)', value: _rpe, min: 1, max: 10, divisions: 9, onChanged: (v) => setState(() => _rpe = v), lowLabel: 'Çok hafif', highLabel: 'Maksimum'),
        if (_type == 'strength') ...[
          const SectionTitle('Setler'),
          for (var i = 0; i < _sets.length; i++) _setRow(i),
          OutlinedButton.icon(
            onPressed: () async {
              final ex = await showModalBottomSheet<Exercise>(
                context: context,
                builder: (c) => ListView(children: [for (final e in ExerciseDb.all.where((e) => e.type == 'Kuvvet' || e.type == 'Kondisyon')) ListTile(title: Text(e.name), subtitle: Text(e.group), onTap: () => Navigator.pop(c, e))]),
              );
              if (ex == null) return;
              final n = _sets.where((s) => s.exerciseKey == ex.key).length;
              final last = _sets.lastWhere((s) => s.exerciseKey == ex.key, orElse: () => WorkoutSet(exerciseKey: ex.key, reps: 10));
              setState(() => _sets.add(WorkoutSet(exerciseKey: ex.key, setNo: n + 1, reps: last.reps, weightKg: last.weightKg)));
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Set ekle'),
          ),
        ],
        const SizedBox(height: 12),
        TextField(controller: _note, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Not (ağrı, his, toparlanma)')),
        const DisclaimerText(text: 'Kalori değerleri MET tabanlı yaklaşık tahminlerdir. Egzersiz sırasında göğüs ağrısı, ciddi nefes darlığı veya baş dönmesi olursa durun ve tıbbi yardım alın.'),
      ]),
    );
  }

  Widget _setRow(int i) {
    final s = _sets[i];
    final reps = TextEditingController(text: s.reps?.toString() ?? ''), w = TextEditingController(text: s.weightKg == null ? '' : TrFormat.num(s.weightKg));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(flex: 3, child: Text('${ExerciseDb.byKey(s.exerciseKey)?.name ?? s.exerciseKey} • set ${s.setNo ?? i + 1}')),
        Expanded(flex: 2, child: TextField(controller: reps, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tekrar', isDense: true), onChanged: (v) => s.reps = int.tryParse(v))),
        const SizedBox(width: 6),
        Expanded(flex: 2, child: TextField(controller: w, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'kg', isDense: true), onChanged: (v) => s.weightKg = TrFormat.parseNum(v))),
        IconButton(onPressed: () => setState(() => _sets.removeAt(i)), icon: const Icon(Icons.close_rounded)),
      ]),
    );
  }
}
