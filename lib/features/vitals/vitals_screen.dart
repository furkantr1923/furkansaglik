import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import '../../data/metrics.dart';

/// Ölçüm ekleme alt sayfası — tüm modüllerden çağrılır.
Future<bool> showAddMeasurement(BuildContext context, String metricKey) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: _AddMeasurementSheet(initial: metricKey)),
  );
  return r ?? false;
}

class _AddMeasurementSheet extends StatefulWidget {
  const _AddMeasurementSheet({required this.initial});
  final String initial;
  @override
  State<_AddMeasurementSheet> createState() => _AddMeasurementSheetState();
}

class _AddMeasurementSheetState extends State<_AddMeasurementSheet> {
  late MetricDef _m = Metrics.byKey(widget.initial) ?? Metrics.weight;
  final _v1 = TextEditingController(), _v2 = TextEditingController(), _note = TextEditingController();
  DateTime _at = DateTime.now();
  String? _ctx;
  final _form = GlobalKey<FormState>();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final v1 = TrFormat.parseNum(_v1.text)!;
    final v2 = _m.dual ? TrFormat.parseNum(_v2.text) : null;
    final repo = context.repo;
    await repo.addMeasurement(Measurement(type: _m.key, value: v1, value2: v2, unit: _m.unit, at: _at, context: _ctx, note: _note.text.trim().isEmpty ? null : _note.text.trim()));
    if (_m.key == 'height') {
      final p = context.read<AppState>().profile;
      if (p != null) {
        p.heightCm = v1;
        await context.read<AppState>().saveProfile(p);
      }
    }
    if (!mounted) return;
    context.read<AppState>().touch();
    final warn = Metrics.urgentWarning(_m.key, v1, v2);
    Navigator.pop(context, true);
    if (warn != null) {
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 40),
          title: const Text('Dikkat gerektiren değer'),
          content: Text(warn),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Anladım'))],
        ),
      );
    } else {
      toast(context, '${_m.label} kaydedildi');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Ölçüm ekle', style: t.textTheme.titleLarge),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final m in Metrics.all)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(m.icon, size: 16, color: m.color),
                    label: Text(m.label),
                    selected: _m.key == m.key,
                    onSelected: (_) => setState(() {
                      _m = m;
                      _ctx = null;
                    }),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: NumberField(
                controller: _v1,
                label: _m.dual ? 'Sistolik (büyük)' : _m.label,
                unit: _m.unit,
                decimal: _m.decimals > 0,
                validator: (v) => v == null ? 'Değer girin' : (v < _m.min || v > _m.max) ? '${TrFormat.num(_m.min)}–${TrFormat.num(_m.max)} aralığında olmalı' : null,
              ),
            ),
            if (_m.dual) ...[
              const SizedBox(width: 12),
              Expanded(
                child: NumberField(
                  controller: _v2,
                  label: _m.secondLabel ?? 'İkinci değer',
                  unit: _m.unit,
                  decimal: false,
                  validator: (v) {
                    if (v == null) return 'Değer girin';
                    if (v < 30 || v > 160) return '30–160 aralığında olmalı';
                    final s = TrFormat.parseNum(_v1.text);
                    if (s != null && v >= s) return 'Diyastolik sistolikten küçük olmalı';
                    return null;
                  },
                ),
              ),
            ],
          ]),
          if (_m.contexts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in _m.contexts) ChoiceChip(label: Text(c), selected: _ctx == c, onSelected: (s) => setState(() => _ctx = s ? c : null)),
            ]),
          ],
          const SizedBox(height: 12),
          DateTimeField(value: _at, onChanged: (d) => setState(() => _at = d)),
          const SizedBox(height: 12),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)')),
          if (_m.info != null) ...[const SizedBox(height: 12), InfoBanner(_m.info!)],
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Kaydet')),
        ]),
      ),
    );
  }
}

/// Ölçümler ve vitaller modülü: BMI, tansiyon sınıfı, geçmiş ve grafikler.
class VitalsScreen extends StatefulWidget {
  const VitalsScreen({super.key, this.initial = 'weight'});
  final String initial;
  @override
  State<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends State<VitalsScreen> {
  late String _sel = widget.initial;
  int _range = 90;
  List<Measurement> _list = [];
  Map<String, Measurement?> _latest = {};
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
    final repo = context.repo;
    final latest = <String, Measurement?>{};
    for (final m in Metrics.vitals) {
      latest[m.key] = await repo.latest(m.key);
    }
    final list = await repo.measurements(_sel, since: _range == 0 ? null : DateTime.now().subtract(Duration(days: _range)));
    if (mounted) {
      setState(() {
      _latest = latest;
      _list = list;
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = Metrics.byKey(_sel)!;
    final p = context.watch<AppState>().profile;
    final h = p?.heightCm ?? _latest['height']?.value;
    final w = _latest['weight']?.value;
    final bmi = Metrics.bmi(w, h);
    final waist = _latest['waist']?.value, hip = _latest['hip']?.value;
    final slope = trendPerDay([for (final x in _list) SeriesPoint(x.at, x.value)]);

    return ModuleScaffold(
      title: 'Ölçümler ve Vitaller',
      subtitle: 'Manuel ölçüm girişi ve gelişim grafikleri',
      icon: Icons.monitor_heart_rounded,
      color: CategoryColors.personal,
      actions: [
        IconButton(
          tooltip: 'AI ile değerlendir',
          icon: const Icon(Icons.auto_awesome_rounded),
          onPressed: () => showAskAi(context,
              module: 'Ölçümler ve Vitaller',
              initial: '${m.label} ölçümlerimi değerlendirir misin?',
              extra: [for (final x in _list.length > 20 ? _list.sublist(_list.length - 20) : _list) '${m.label} ${TrFormat.dateTime(x.at)}: ${TrFormat.num(x.value)}${x.value2 != null ? '/${x.value2!.round()}' : ''} ${m.unit}${x.context != null ? ' (${x.context})' : ''}']),
        ),
      ],
      fab: FloatingActionButton.extended(onPressed: () => showAddMeasurement(context, _sel), icon: const Icon(Icons.add_rounded), label: const Text('Ölçüm ekle')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResponsiveGrid(minItemWidth: 165, children: [
          MetricTile(
            icon: Icons.calculate_rounded,
            label: 'Beden kitle indeksi',
            value: bmi == null ? '—' : TrFormat.num(bmi),
            unit: 'kg/m²',
            caption: bmi == null ? 'Boy ve kilo gerekli' : Metrics.bmiClass(bmi).$1,
            color: bmi == null ? AppColors.turquoise : Metrics.bmiClass(bmi).$2,
          ),
          if (_latest['bp'] != null)
            MetricTile(
              icon: Icons.favorite_rounded,
              label: 'Son tansiyon',
              value: '${_latest['bp']!.value.round()}/${_latest['bp']!.value2?.round() ?? '-'}',
              unit: 'mmHg',
              caption: Metrics.bpClass(_latest['bp']!.value, _latest['bp']!.value2 ?? 0).$1,
              color: Metrics.bpClass(_latest['bp']!.value, _latest['bp']!.value2 ?? 0).$2,
            ),
          if (waist != null && hip != null && hip > 0)
            MetricTile(icon: Icons.straighten_rounded, label: 'Bel/kalça oranı', value: TrFormat.num(waist / hip, decimals: 2), caption: 'Son ölçümlerden'),
          if (waist != null && h != null)
            MetricTile(icon: Icons.straighten_rounded, label: 'Bel/boy oranı', value: TrFormat.num(waist / h, decimals: 2), caption: waist / h >= 0.5 ? '0,5 ve üzeri: risk artışıyla ilişkili' : '0,5 altı'),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final x in Metrics.vitals)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(x.icon, size: 16, color: x.color),
                  label: Text(x.label),
                  selected: _sel == x.key,
                  onSelected: (_) {
                    setState(() => _sel = x.key);
                    _load();
                  },
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(m.label, style: t.textTheme.titleMedium)),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: 30, label: Text('30g')), ButtonSegment(value: 90, label: Text('90g')), ButtonSegment(value: 365, label: Text('1y')), ButtonSegment(value: 0, label: Text('Tümü'))],
                selected: {_range},
                onSelectionChanged: (s) {
                  setState(() => _range = s.first);
                  _load();
                },
              ),
            ]),
            const SizedBox(height: 14),
            TrendChart(
              series: [
                ChartSeries(name: m.dual ? 'Sistolik' : m.label, points: [for (final x in _list) SeriesPoint(x.at, x.value)], color: m.color),
                if (m.dual) ChartSeries(name: 'Diyastolik', points: [for (final x in _list) if (x.value2 != null) SeriesPoint(x.at, x.value2!)], color: AppColors.info),
              ],
              unit: m.unit,
              decimals: m.decimals,
            ),
            const SizedBox(height: 10),
            if (_list.isNotEmpty)
              Wrap(spacing: 16, runSpacing: 6, children: [
                _stat('Ölçüm', '${_list.length}'),
                _stat('Ortalama', TrFormat.num(_list.map((e) => e.value).reduce((a, b) => a + b) / _list.length, decimals: m.decimals)),
                _stat('En düşük', TrFormat.num(_list.map((e) => e.value).reduce((a, b) => a < b ? a : b), decimals: m.decimals)),
                _stat('En yüksek', TrFormat.num(_list.map((e) => e.value).reduce((a, b) => a > b ? a : b), decimals: m.decimals)),
                if (slope != null) _stat('Eğilim', '${slope >= 0 ? '+' : ''}${TrFormat.num(slope * 7, decimals: 2)} ${m.unit}/hafta'),
              ]),
            if (_list.length >= 2 && _list.length < 5)
              const Padding(padding: EdgeInsets.only(top: 8), child: Text('Eğilim hesaplaması için en az 3 ölçüm gerekir; az sayıda ölçüm yanıltıcı olabilir.', style: TextStyle(fontSize: 12))),
          ]),
        ),
        if (m.info != null) ...[const SizedBox(height: 12), InfoBanner(m.info!)],
        const SectionTitle('Ölçüm geçmişi'),
        if (_list.isEmpty)
          EmptyState(icon: m.icon, title: 'Bu aralıkta ${m.label.toLowerCase()} kaydı yok', action: 'Ölçüm ekle', onAction: () => showAddMeasurement(context, _sel))
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final x in _list.reversed.take(60))
                Dismissible(
                  key: ValueKey(x.id),
                  direction: DismissDirection.endToStart,
                  background: Container(color: AppColors.danger, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete_rounded, color: Colors.white)),
                  confirmDismiss: (_) => confirm(context, title: 'Ölçüm silinsin mi?', message: 'Bu kayıt kalıcı olarak silinecek.', ok: 'Sil', danger: true),
                  onDismissed: (_) async {
                    await context.repo.deleteMeasurement(x.id!);
                    if (mounted) context.read<AppState>().touch();
                  },
                  child: ListTile(
                    leading: Icon(m.icon, color: m.color),
                    title: Text('${TrFormat.num(x.value, decimals: m.decimals)}${x.value2 != null ? '/${TrFormat.num(x.value2, decimals: 0)}' : ''} ${m.unit}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([TrFormat.dateTime(x.at), if (x.context != null) x.context!, if (x.note != null) x.note!].join(' • ')),
                    trailing: m.key == 'bp' ? StatusChip(Metrics.bpClass(x.value, x.value2 ?? 0).$1, color: Metrics.bpClass(x.value, x.value2 ?? 0).$2) : null,
                  ),
                ),
            ]),
          ),
        const DisclaimerText(text: 'Sınıflamalar genel yetişkin kılavuzlarına dayanır (DSÖ BMI, ESC/ESH 2018 tansiyon). Tek ölçüm tanı koydurmaz; değerlendirme hekiminize aittir.'),
      ]),
    );
  }

  Widget _stat(String l, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l, style: const TextStyle(fontSize: 11.5)),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      ]);
}
