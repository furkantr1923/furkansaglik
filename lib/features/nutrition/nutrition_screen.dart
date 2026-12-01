import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import '../../data/food_db.dart';

class NutritionTargets {
  NutritionTargets(this.kcal, this.water, this.note);
  final double kcal, water;
  final String note;

  /// Mifflin-St Jeor + aktivite katsayısı; kilo verme hedefinde ılımlı açık (alt sınırlarla).
  static NutritionTargets compute(Profile? p, double? weight, double waterTarget) {
    if (p == null || weight == null || p.heightCm == null) {
      return NutritionTargets(2000, waterTarget, 'Kişisel hedef için kilo ve boy girin; genel 2000 kcal referansı kullanılıyor.');
    }
    final base = 10 * weight + 6.25 * p.heightCm! - 5 * p.age + (p.isFemale ? -161 : 5);
    final f = switch (p.activityLevel) { 'Hareketsiz' => 1.2, 'Az hareketli' => 1.375, 'Orta derecede aktif' => 1.55, 'Çok aktif' => 1.725, _ => 1.3 };
    var k = base * f;
    var note = 'Tahmini enerji ihtiyacı (Mifflin-St Jeor).';
    if (p.goals.contains('Kilo vermek')) {
      k = math.max(k - 400, p.isFemale ? 1300 : 1500);
      note = 'Kilo verme hedefi için ılımlı enerji açığı uygulandı (çok düşük kalorili diyetler önerilmez).';
    } else if (p.goals.contains('Kilo almak') || p.goals.contains('Kas kazanmak')) {
      k += 300;
      note = 'Kilo/kas kazanımı hedefi için ılımlı enerji fazlası uygulandı.';
    }
    return NutritionTargets((k / 10).round() * 10, waterTarget, note);
  }
}

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});
  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  DateTime _day = DateTime.now();
  List<FoodEntry> _foods = [];
  double _water = 0, _waterTarget = 2000;
  double? _weight;
  List<FoodEntry> _week = [];
  Map<DateTime, double> _waterWeek = {};
  int _v = -1;
  String? _ai, _aiProv, _aiErr;
  bool _aiBusy = false;

  static const meals = ['Kahvaltı', 'Öğle', 'Akşam', 'Ara öğün'];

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
    final r = context.repo;
    final f = await r.foods(_day);
    final w = await r.waterOn(_day);
    final t = double.tryParse(await r.getSetting('water_target_ml') ?? '') ?? 2000;
    final wt = (await r.latest('weight'))?.value;
    final from = DateTime.now().subtract(const Duration(days: 6));
    final week = await r.foodsBetween(from, DateTime.now());
    final ww = await r.waterByDay(from);
    if (mounted) {
      setState(() {
      _foods = f;
      _water = w;
      _waterTarget = t;
      _weight = wt;
      _week = week;
      _waterWeek = ww;
    });
    }
  }

  double _sum(double? Function(FoodEntry) g, [List<FoodEntry>? l]) => (l ?? _foods).fold(0.0, (a, e) => a + (g(e) ?? 0));

  Future<void> _water_(double ml) async {
    await context.repo.addWater(ml, DateTime(_day.year, _day.month, _day.day, DateTime.now().hour, DateTime.now().minute));
    if (mounted) context.read<AppState>().touch();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Beslenme Merkezi',
      subtitle: 'Complete Nutrition AI',
      icon: Icons.restaurant_rounded,
      color: CategoryColors.lifestyle,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Günlük'), Tab(text: 'Haftalık rapor')]),
      fab: FloatingActionButton.extended(onPressed: () => _addFood(), icon: const Icon(Icons.add_rounded), label: const Text('Yiyecek ekle')),
      body: TabBarView(controller: _tabs, children: [_daily(), _weekly()]),
    );
  }

  Widget _daily() {
    final p = context.watch<AppState>().profile;
    final tg = NutritionTargets.compute(p, _weight, _waterTarget);
    final kcal = _sum((e) => e.kcal), pr = _sum((e) => e.protein), cb = _sum((e) => e.carb), ft = _sum((e) => e.fat);
    final t = Theme.of(context);
    final isToday = TrFormat.isoDate(_day) == TrFormat.isoDate(DateTime.now());
    final ironTarget = p != null && p.isFemale && p.age >= 19 && p.age <= 50 ? 18.0 : 8.0;
    final micro = [
      ('Lif', _sum((e) => e.fiber), 25.0, 'g', true),
      ('Sodyum', _sum((e) => e.sodium), 2000.0, 'mg', false),
      ('Kalsiyum', _sum((e) => e.calcium), 1000.0, 'mg', true),
      ('Demir', _sum((e) => e.iron), ironTarget, 'mg', true),
      ('C vitamini', _sum((e) => e.vitc), p?.isFemale == true ? 75.0 : 90.0, 'mg', true),
      ('Şeker', _sum((e) => e.sugar), 50.0, 'g', false),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 100), children: [
      Row(children: [
        IconButton(onPressed: () {
          setState(() => _day = _day.subtract(const Duration(days: 1)));
          _load();
        }, icon: const Icon(Icons.chevron_left_rounded)),
        Expanded(child: Text(isToday ? 'Bugün' : TrFormat.longDate(_day), textAlign: TextAlign.center, style: t.textTheme.titleMedium)),
        IconButton(onPressed: isToday ? null : () {
          setState(() => _day = _day.add(const Duration(days: 1)));
          _load();
        }, icon: const Icon(Icons.chevron_right_rounded)),
      ]),
      AppCard(
        child: Column(children: [
          Row(children: [
            RingProgress(value: kcal / tg.kcal, size: 104, color: kcal > tg.kcal * 1.1 ? AppColors.warning : AppColors.success, center: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(TrFormat.num(kcal, decimals: 0), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
              Text('/ ${TrFormat.num(tg.kcal, decimals: 0)} kcal', style: const TextStyle(fontSize: 11)),
            ])),
            const SizedBox(width: 16),
            Expanded(
              child: Column(children: [
                _macro('Protein', pr, AppColors.info, kcal == 0 ? 0 : pr * 4 / kcal),
                _macro('Karbonhidrat', cb, AppColors.warning, kcal == 0 ? 0 : cb * 4 / kcal),
                _macro('Yağ', ft, AppColors.pink, kcal == 0 ? 0 : ft * 9 / kcal),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          Text(tg.note, style: t.textTheme.bodySmall),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.water_drop_rounded, color: AppColors.info),
            const SizedBox(width: 8),
            Text('Su takibi', style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            Text('${TrFormat.num(_water / 1000, decimals: 2)} / ${TrFormat.num(_waterTarget / 1000, decimals: 1)} L', style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: (_water / _waterTarget).clamp(0, 1), minHeight: 14, color: AppColors.info)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final ml in [150.0, 200.0, 250.0, 500.0]) ActionChip(avatar: const Icon(Icons.add_rounded, size: 16), label: Text('${ml.round()} ml'), onPressed: () => _water_(ml)),
            ActionChip(avatar: const Icon(Icons.undo_rounded, size: 16), label: const Text('Geri al'), onPressed: () async {
              await context.repo.undoLastWater(_day);
              if (mounted) context.read<AppState>().touch();
            }),
            ActionChip(avatar: const Icon(Icons.flag_rounded, size: 16), label: const Text('Hedef'), onPressed: () async {
              final c = TextEditingController(text: _waterTarget.round().toString());
              final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Günlük su hedefi'), content: NumberField(controller: c, label: 'Hedef', unit: 'ml', decimal: false), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet'))]));
              final v = TrFormat.parseNum(c.text);
              if (ok == true && v != null && v >= 500 && v <= 6000) {
                await context.repo.setSetting('water_target_ml', v.round().toString());
                if (mounted) context.read<AppState>().touch();
              }
            }),
          ]),
          Text('Kalp veya böbrek hastalığı nedeniyle sıvı kısıtlamanız varsa hekiminizin önerdiği miktarı hedef olarak girin.', style: t.textTheme.bodySmall),
        ]),
      ),
      const SectionTitle('Vitamin ve mineraller (bugün, yaklaşık)'),
      ResponsiveGrid(minItemWidth: 160, children: [
        for (final m in micro)
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.$1, style: t.textTheme.labelLarge),
              Text('${TrFormat.num(m.$2, decimals: 0)} / ${TrFormat.num(m.$3, decimals: 0)} ${m.$4}', style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: (m.$2 / m.$3).clamp(0, 1), color: m.$5 ? AppColors.success : (m.$2 > m.$3 ? AppColors.danger : AppColors.warning), borderRadius: BorderRadius.circular(6)),
              Text(m.$5 ? 'önerilen günlük' : 'üst sınır', style: t.textTheme.bodySmall),
            ]),
          ),
      ]),
      const SizedBox(height: 4),
      Text('Referanslar: DSÖ (sodyum < 2000 mg, serbest şeker < enerjinin %10\'u), NIH Diyet Takviyeleri Ofisi (kalsiyum, demir, C vitamini).', style: t.textTheme.bodySmall),
      for (final meal in meals) ...[
        SectionTitle(meal, action: 'Ekle', onAction: () => _addFood(meal: meal)),
        Builder(builder: (_) {
          final list = _foods.where((f) => f.meal == meal).toList();
          if (list.isEmpty) return Text('Kayıt yok', style: t.textTheme.bodySmall);
          return AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final f in list)
                ListTile(
                  title: Row(children: [
                    Flexible(child: Text(f.name)),
                    if (f.estimated) const Padding(padding: EdgeInsets.only(left: 6), child: StatusChip('tahmini', color: AppColors.warning)),
                  ]),
                  subtitle: Text('${f.grams == null ? '' : '${TrFormat.num(f.grams, decimals: 0)} g • '}P ${TrFormat.num(f.protein, decimals: 0)} g • K ${TrFormat.num(f.carb, decimals: 0)} g • Y ${TrFormat.num(f.fat, decimals: 0)} g'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${TrFormat.num(f.kcal, decimals: 0)} kcal', style: const TextStyle(fontWeight: FontWeight.w700)),
                    IconButton(icon: const Icon(Icons.delete_outline_rounded, size: 20), onPressed: () async {
                      await context.repo.deleteFood(f.id!);
                      if (mounted) context.read<AppState>().touch();
                    }),
                  ]),
                ),
            ]),
          );
        }),
      ],
      const DisclaimerText(text: 'Besin değerleri yaklaşık ortalamalardır; fotoğraftan hesaplanan değerler tahminidir. Özel diyet gereksinimleriniz için diyetisyeninize danışın.'),
    ]);
  }

  Widget _macro(String l, double g, Color c, double ratio) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Text(l), const Spacer(), Text('${TrFormat.num(g, decimals: 0)} g • %${(ratio * 100).round()}', style: const TextStyle(fontWeight: FontWeight.w700))]),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: ratio.clamp(0, 1), color: c, borderRadius: BorderRadius.circular(6), minHeight: 7),
        ]),
      );

  Widget _weekly() {
    final days = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    final kcalByDay = [for (final d in days) _sum((e) => e.kcal, _week.where((f) => TrFormat.isoDate(f.date) == TrFormat.isoDate(d)).toList())];
    final waterByDay = [for (final d in days) _waterWeek.entries.where((e) => TrFormat.isoDate(e.key) == TrFormat.isoDate(d)).fold(0.0, (a, e) => a + e.value)];
    final logged = kcalByDay.where((k) => k > 0).length;
    final avg = logged == 0 ? 0 : kcalByDay.fold(0.0, (a, b) => a + b) / logged;
    final p = context.watch<AppState>().profile;
    final tg = NutritionTargets.compute(p, _weight, _waterTarget);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Günlük enerji (son 7 gün)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          DailyBarChart(days: days, values: kcalByDay, target: tg.kcal, unit: 'kcal', color: AppColors.success),
          Text('Kayıt yapılan $logged günün ortalaması: ${TrFormat.num(avg, decimals: 0)} kcal (kayıtsız günler ortalamaya dahil edilmedi).'),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Su tüketimi (son 7 gün)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          DailyBarChart(days: days, values: waterByDay, target: _waterTarget, unit: 'ml', color: AppColors.info),
        ]),
      ),
      const SizedBox(height: 12),
      if (_ai != null) AiAnswerCard(text: _ai!, provider: _aiProv, title: 'Beslenme önerileri'),
      if (_aiErr != null) InfoBanner(_aiErr!, kind: BannerKind.warning),
      FilledButton.icon(
        onPressed: _aiBusy || _week.isEmpty ? null : () async {
          if (!await ensureAiConsent(context)) return;
          setState(() {
            _aiBusy = true;
            _aiErr = null;
          });
          try {
            final s = context.services;
            final pr = _sum((e) => e.protein, _week), cb = _sum((e) => e.carb, _week), ft = _sum((e) => e.fat, _week), fib = _sum((e) => e.fiber, _week), na = _sum((e) => e.sodium, _week), sug = _sum((e) => e.sugar, _week);
            final names = _week.map((e) => e.name).toSet().take(40).join(', ');
            final r = await s.healthAi.ask(
              'Son 7 günlük beslenme kayıtlarıma göre ($logged gün kayıtlı) kısa ve uygulanabilir öneriler ver. Günlük ortalama enerji ${avg.round()} kcal (tahmini hedef ${tg.kcal.round()}). '
              'Haftalık toplam: protein ${pr.round()} g, karbonhidrat ${cb.round()} g, yağ ${ft.round()} g, lif ${fib.round()} g, sodyum ${na.round()} mg, şeker ${sug.round()} g. '
              'Yediğim besinler: $names. Kayıt eksikliği olabileceğini dikkate al. Kısıtlayıcı/aşırı diyet önerme.',
              module: 'Beslenme',
              includeHistory: s.state.aiShareHistory,
            );
            setState(() {
              _ai = r.text;
              _aiProv = r.provider;
            });
          } on AiException catch (e) {
            setState(() => _aiErr = e.userMessage);
          } finally {
            if (mounted) setState(() => _aiBusy = false);
          }
        },
        icon: const Icon(Icons.auto_awesome_rounded),
        label: Text(_aiBusy ? 'Hazırlanıyor…' : 'AI beslenme önerileri'),
      ),
    ]);
  }

  Future<void> _addFood({String? meal}) async {
    final defaultMeal = meal ?? switch (DateTime.now().hour) { < 11 => 'Kahvaltı', < 16 => 'Öğle', < 21 => 'Akşam', _ => 'Ara öğün' };
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: _AddFoodSheet(day: _day, meal: defaultMeal)),
    );
    if (ok == true && mounted) context.read<AppState>().touch();
  }
}

class _AddFoodSheet extends StatefulWidget {
  const _AddFoodSheet({required this.day, required this.meal});
  final DateTime day;
  final String meal;
  @override
  State<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends State<_AddFoodSheet> {
  late String _meal = widget.meal;
  String _q = '';
  Food? _sel;
  final _grams = TextEditingController();
  bool _busy = false;
  String? _err;
  List<Map<String, dynamic>>? _aiItems;
  String? _aiNote;

  DateTime get _at => DateTime(widget.day.year, widget.day.month, widget.day.day, DateTime.now().hour, DateTime.now().minute);

  Future<void> _saveDb() async {
    final f = _sel!;
    final g = TrFormat.parseNum(_grams.text) ?? f.portionG;
    final k = g / 100;
    await context.repo.addFood(FoodEntry(
      date: _at, meal: _meal, name: f.name, grams: g, kcal: f.kcal * k, protein: f.protein * k, carb: f.carb * k, fat: f.fat * k,
      fiber: f.fiber * k, sugar: f.sugar * k, sodium: f.sodium * k, calcium: f.calcium * k, iron: f.iron * k, vitc: f.vitc * k, source: 'veritabani', estimated: false,
    ));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _photo() async {
    if (!await ensureAiConsent(context)) return;
    final s = context.services;
    PickedFile? f;
    try {
      f = await s.files.takePhoto();
    } on FileTooLarge catch (e) {
      setState(() => _err = e.toString());
      return;
    }
    if (f == null) return;
    final q = FileService.assessQuality(f.bytes);
    setState(() {
      _busy = true;
      _err = q.ok ? null : 'Görüntü kalitesi düşük: ${q.issues.join(' ')} Tahmin daha az güvenilir olabilir.';
    });
    try {
      final j = await s.healthAi.askJson(
        'Fotoğraftaki yemekleri tanı ve porsiyonları TAHMİN et. Her yiyecek için gram ve 100 g değil, o porsiyonun toplam besin değerlerini ver. '
        'Emin olmadığın yiyecekleri "uncertain": true işaretle. Yemek görmüyorsan boş liste döndür. '
        'Biçim: {"items":[{"name":"","grams":0,"kcal":0,"protein":0,"carb":0,"fat":0,"fiber":0,"sugar":0,"sodium_mg":0,"uncertain":false}],"note":""}',
        attachments: [AiAttachment(mime: 'image/jpeg', bytes: FileService.downscaleForAi(f.bytes))],
        includeHistory: false,
        task: 'food_photo',
      );
      setState(() {
        _aiItems = (j['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _aiNote = j['note'] as String?;
        if (_aiItems!.isEmpty) _err = 'Fotoğrafta yemek tanınamadı.';
      });
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAi() async {
    double d(Object? v) => v is num ? v.toDouble() : 0;
    for (final it in _aiItems!) {
      await context.repo.addFood(FoodEntry(
        date: _at, meal: _meal, name: '${it['name']}', grams: d(it['grams']), kcal: d(it['kcal']), protein: d(it['protein']), carb: d(it['carb']), fat: d(it['fat']),
        fiber: d(it['fiber']), sugar: d(it['sugar']), sodium: d(it['sodium_mg']), source: 'ai_foto', estimated: true,
      ));
    }
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _manual() async {
    final name = TextEditingController(), kcal = TextEditingController(), p = TextEditingController(), c = TextEditingController(), f = TextEditingController(), g = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elle besin girişi'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Besin adı')),
              const SizedBox(height: 8),
              NumberField(controller: g, label: 'Miktar', unit: 'g'),
              const SizedBox(height: 8),
              NumberField(controller: kcal, label: 'Enerji', unit: 'kcal'),
              const SizedBox(height: 8),
              Row(children: [Expanded(child: NumberField(controller: p, label: 'Protein', unit: 'g')), const SizedBox(width: 6), Expanded(child: NumberField(controller: c, label: 'Karb.', unit: 'g')), const SizedBox(width: 6), Expanded(child: NumberField(controller: f, label: 'Yağ', unit: 'g'))]),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle'))],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await context.repo.addFood(FoodEntry(
      date: _at, meal: _meal, name: name.text.trim(), grams: TrFormat.parseNum(g.text), kcal: TrFormat.parseNum(kcal.text) ?? 0, protein: TrFormat.parseNum(p.text) ?? 0,
      carb: TrFormat.parseNum(c.text) ?? 0, fat: TrFormat.parseNum(f.text) ?? 0, source: 'manuel',
    ));
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final results = FoodDb.search(_q, TrFormat.fold);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (c, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Text('Yiyecek ekle', style: t.textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [for (final m in _NutritionScreenState.meals) ChoiceChip(label: Text(m), selected: _meal == m, onSelected: (_) => setState(() => _meal = m))]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _photo, icon: const Icon(Icons.photo_camera_rounded), label: const Text('Fotoğraftan tahmin'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _manual, icon: const Icon(Icons.edit_rounded), label: const Text('Elle gir'))),
        ]),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: BusyOverlay(message: 'Yemek tanınıyor…')),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 12), child: InfoBanner(_err!, kind: BannerKind.warning)),
        if (_aiItems != null && _aiItems!.isNotEmpty) ...[
          const SizedBox(height: 12),
          const InfoBanner('Fotoğraftan hesaplanan besin değerleri TAHMİNİDİR; porsiyon ve tarif farkları nedeniyle gerçek değerden sapabilir.', kind: BannerKind.warning),
          for (final it in _aiItems!)
            ListTile(
              title: Text('${it['name']}${it['uncertain'] == true ? ' (emin değil)' : ''}'),
              subtitle: Text('~${it['grams']} g • P ${it['protein']} • K ${it['carb']} • Y ${it['fat']}'),
              trailing: Text('~${it['kcal']} kcal', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          if ((_aiNote ?? '').isNotEmpty) Text(_aiNote!, style: t.textTheme.bodySmall),
          FilledButton(onPressed: _saveAi, child: const Text('Tahmini değerlerle ekle')),
        ],
        const SizedBox(height: 14),
        TextField(onChanged: (v) => setState(() {
          _q = v;
          _sel = null;
        }), decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Besin ara (ör. mercimek, yoğurt, simit)')),
        const SizedBox(height: 8),
        if (_sel != null)
          AppCard(
            borderColor: AppColors.turquoise,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_sel!.name, style: t.textTheme.titleMedium),
              Text('100 g: ${TrFormat.num(_sel!.kcal, decimals: 0)} kcal • P ${TrFormat.num(_sel!.protein)} g • K ${TrFormat.num(_sel!.carb)} g • Y ${TrFormat.num(_sel!.fat)} g'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final mult in [0.5, 1.0, 1.5, 2.0])
                  ActionChip(label: Text('${TrFormat.num(mult, decimals: 1)} × ${_sel!.portionName}'), onPressed: () => setState(() => _grams.text = TrFormat.num(_sel!.portionG * mult, decimals: 0))),
              ]),
              const SizedBox(height: 8),
              NumberField(controller: _grams, label: 'Miktar', unit: 'g', hint: '${_sel!.portionG.round()}'),
              const SizedBox(height: 8),
              FilledButton(onPressed: _saveDb, child: const Text('Ekle')),
            ]),
          ),
        for (final f in results.take(60))
          ListTile(
            dense: true,
            title: Text(f.name),
            subtitle: Text('${f.category} • ${f.portionName} (${f.portionG.round()} g)'),
            trailing: Text('${TrFormat.num(f.kcal * f.portionG / 100, decimals: 0)} kcal'),
            onTap: () => setState(() {
              _sel = f;
              _grams.text = TrFormat.num(f.portionG, decimals: 0);
            }),
          ),
      ]),
    );
  }
}
