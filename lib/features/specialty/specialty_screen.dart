import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import '../../data/lab_catalog.dart';
import '../../data/metrics.dart';
import '../../data/specialties.dart';
import '../anatomy/anatomy_screen.dart';
import '../lab/lab_screen.dart';
import '../vitals/vitals_screen.dart';
import 'tools_a.dart';
import 'tools_b.dart';

/// 20 uzmanlık modülünün ortak, veri odaklı ekranı. Her modül ortak sağlık profili, ölçüm ve
/// tahlil altyapısını kullanır; kendine özgü araçları gerçek kayıt üretir.
class SpecialtyScreen extends StatefulWidget {
  const SpecialtyScreen({super.key, required this.def});
  final SpecialtyDef def;
  @override
  State<SpecialtyScreen> createState() => _SpecialtyScreenState();
}

class _SpecialtyScreenState extends State<SpecialtyScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.def;
    return ModuleScaffold(
      title: d.title,
      subtitle: d.subtitle,
      icon: d.icon,
      color: d.color,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Araçlar'), Tab(text: 'Özet ve veriler'), Tab(text: 'Bilgi')]),
      fab: FloatingActionButton.extended(
        backgroundColor: d.color,
        foregroundColor: Colors.white,
        onPressed: () async {
          final extra = await _context();
          if (!context.mounted) return;
          showAskAi(context, module: d.title, extra: extra, hint: '${d.title} ile ilgili sorunuz…');
        },
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('AI\'ye sor'),
      ),
      body: TabBarView(controller: _tabs, children: [
        ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
          InfoBanner(d.intro, icon: d.icon),
          const SizedBox(height: 12),
          for (final tool in d.tools) ...[buildTool(tool, d), const SizedBox(height: 14)],
        ]),
        _SummaryTab(def: d),
        _InfoTab(def: d),
      ]),
    );
  }

  /// AI'ye gönderilecek modül bağlamı (minimum veri).
  Future<List<String>> _context() async {
    final repo = context.repo;
    final out = <String>[];
    for (final k in widget.def.metrics) {
      final m = Metrics.byKey(k);
      final l = await repo.measurements(k, since: DateTime.now().subtract(const Duration(days: 60)));
      if (m != null && l.isNotEmpty) out.add('${m.label} son ölçümler: ${l.reversed.take(5).map((e) => '${TrFormat.num(e.value, decimals: m.decimals)}${e.value2 != null ? '/${e.value2!.round()}' : ''}').join(', ')} ${m.unit}');
    }
    for (final k in widget.def.labKeys) {
      final h = await repo.labHistory(k);
      if (h.isNotEmpty) out.add('${LabCatalog.byKey(k)?.name ?? k}: ${TrFormat.num(h.last.value, decimals: 2)} ${h.last.unit ?? ''} (${TrFormat.date(h.last.reportDate)}, durum ${h.last.flag})');
    }
    final entries = await repo.entries(widget.def.key);
    if (entries.isNotEmpty) out.add('Bu modüldeki son kayıtlar: ${entries.take(5).map((e) => '${TrFormat.date(e.createdAt)} ${e.kind}: ${e.data.entries.where((x) => x.value is! List && x.value is! Map).map((x) => '${x.key}=${x.value}').join(', ')}').join(' | ')}');
    return out;
  }
}

Widget buildTool(SpecTool t, SpecialtyDef d) => switch (t) {
      SpecTool.symptomDiary => SymptomDiaryTool(module: d.key, color: d.color),
      SpecTool.painDiary => PainDiaryTool(module: d.key),
      SpecTool.homeExercise => HomeExerciseTool(module: d.key),
      SpecTool.photoTimeline => PhotoTimelineTool(module: d.key, title: d.key == 'postop' ? 'Yara iyileşme zaman çizelgesi' : 'Cilt fotoğraf zaman çizelgesi'),
      SpecTool.amsler => const AmslerTool(),
      SpecTool.screenBreak => const ScreenBreakTool(),
      SpecTool.dentalHygiene => const DentalHygieneTool(),
      SpecTool.allergyRegistry => const AllergyRegistryTool(),
      SpecTool.recovery => const RecoveryTool(),
      SpecTool.appointmentPrep => const AppointmentPrepTool(),
      SpecTool.hearingCheck => const HearingCheckTool(),
      SpecTool.bpCategories => const BpCategoriesTool(),
      SpecTool.reactionTime => const ReactionTimeTool(),
      SpecTool.headacheDiary => const HeadacheDiaryTool(),
      SpecTool.bristol => const BristolTool(),
      SpecTool.egfr => const EgfrTool(),
      SpecTool.breathing => const BreathingShortcutTool(),
      SpecTool.fib4 => const Fib4Tool(),
      SpecTool.posture => const PostureTool(),
      SpecTool.calcium => const CalciumTool(),
      SpecTool.cycle => const CycleTool(),
      SpecTool.ipss => const IpssTool(),
    };

class _SummaryTab extends StatefulWidget {
  const _SummaryTab({required this.def});
  final SpecialtyDef def;
  @override
  State<_SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<_SummaryTab> {
  Map<String, List<Measurement>> _m = {};
  Map<String, List<LabResult>> _labs = {};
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
    final m = <String, List<Measurement>>{};
    for (final k in widget.def.metrics) {
      m[k] = await repo.measurements(k, since: DateTime.now().subtract(const Duration(days: 180)));
    }
    final l = <String, List<LabResult>>{};
    for (final k in widget.def.labKeys) {
      final h = await repo.labHistory(k);
      if (h.isNotEmpty) l[k] = h;
    }
    if (mounted) {
      setState(() {
      _m = m;
      _labs = l;
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.def;
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      if (d.metrics.isEmpty && d.labKeys.isEmpty) const Text('Bu modülün verileri "Araçlar" sekmesindeki kayıtlardan oluşur.'),
      for (final k in d.metrics) ...[
        Builder(builder: (_) {
          final def = Metrics.byKey(k)!;
          final list = _m[k] ?? [];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(def.icon, color: def.color),
                  const SizedBox(width: 8),
                  Expanded(child: Text(def.label, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  TextButton.icon(onPressed: () => showAddMeasurement(context, k), icon: const Icon(Icons.add_rounded), label: const Text('Ekle')),
                ]),
                if (list.isNotEmpty)
                  Text('Son: ${TrFormat.num(list.last.value, decimals: def.decimals)}${list.last.value2 != null ? '/${list.last.value2!.round()}' : ''} ${def.unit} • ${TrFormat.dateTime(list.last.at)}${k == 'bp' ? ' • ${Metrics.bpClass(list.last.value, list.last.value2 ?? 0).$1}' : ''}'),
                const SizedBox(height: 8),
                TrendChart(
                  series: [
                    ChartSeries(name: def.label, points: [for (final x in list) SeriesPoint(x.at, x.value)], color: def.color),
                    if (def.dual) ChartSeries(name: 'Diyastolik', points: [for (final x in list) if (x.value2 != null) SeriesPoint(x.at, x.value2!)], color: AppColors.info),
                  ],
                  unit: def.unit,
                  decimals: def.decimals,
                  height: 160,
                ),
              ]),
            ),
          );
        }),
      ],
      if (d.labKeys.isNotEmpty) ...[
        SectionTitle('İlgili tahliller', action: 'Laboratuvar', onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LabScreen()))),
        if (_labs.isEmpty) Text('Bu alanla ilgili tahlil kaydı yok (${d.labKeys.map((k) => LabCatalog.byKey(k)?.name ?? k).join(', ')}).', style: t.textTheme.bodySmall),
        for (final e in _labs.entries)
          Card(
            child: ListTile(
              title: Text(LabCatalog.byKey(e.key)?.name ?? e.value.last.testName),
              subtitle: Text('${e.value.length} sonuç • son ${TrFormat.date(e.value.last.reportDate)} • Ref ${e.value.last.refText ?? '${TrFormat.num(e.value.last.refLow)}–${TrFormat.num(e.value.last.refHigh)}'}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${TrFormat.num(e.value.last.value, decimals: 2)} ${e.value.last.unit ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 6),
                StatusChip.flag(e.value.last.flag),
              ]),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabTestHistory(testKey: e.key, name: e.value.last.testName))),
            ),
          ),
      ],
    ]);
  }
}

class _InfoTab extends StatelessWidget {
  const _InfoTab({required this.def});
  final SpecialtyDef def;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      if (def.specialist != null)
        AppCard(child: Row(children: [Icon(Icons.local_hospital_rounded, color: def.color), const SizedBox(width: 12), Expanded(child: Text('İlgili uzmanlık alanı: ${def.specialist}'))])),
      if (def.anatomyScene != null) ...[const SizedBox(height: 10), AnatomyMiniCard(scene: def.anatomyScene!, title: 'İlgili anatomi modeli')],
      const SectionTitle('Bilgi kartları'),
      for (final e in def.education)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(e.body),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => launchUrl(Uri.parse(e.source.url), mode: LaunchMode.externalApplication),
                child: Text('Kaynak: ${e.source.name} — ${e.source.url} (erişim: ${e.source.accessed})', style: t.textTheme.bodySmall?.copyWith(color: AppColors.info, decoration: TextDecoration.underline)),
              ),
            ]),
          ),
        ),
      const DisclaimerText(),
    ]);
  }
}

/// Genel belirti günlüğü — tüm uzmanlık modüllerinde.
class SymptomDiaryTool extends StatefulWidget {
  const SymptomDiaryTool({super.key, required this.module, required this.color});
  final String module;
  final Color color;
  @override
  State<SymptomDiaryTool> createState() => _SymptomDiaryToolState();
}

class _SymptomDiaryToolState extends State<SymptomDiaryTool> {
  List<JsonRecord> _items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await context.repo.entries(widget.module, kind: 'symptom');
    if (mounted) setState(() => _items = l);
  }

  Future<void> _add() async {
    final c = TextEditingController();
    var sev = 3.0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Şikâyet kaydı'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: c, autofocus: true, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Belirti / gözlem')),
              const SizedBox(height: 8),
              LabeledSlider(label: 'Şiddet', value: sev, onChanged: (v) => setS(() => sev = v)),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet'))],
        ),
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    await context.repo.addEntry(widget.module, 'symptom', {'text': c.text.trim(), 'severity': sev.round()});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return ToolCard(
      title: 'Şikâyet günlüğü',
      icon: Icons.edit_note_rounded,
      color: widget.color,
      action: 'Ekle',
      onAction: _add,
      child: Column(children: [
        if (_items.isEmpty) const Align(alignment: Alignment.centerLeft, child: Text('Kayıt yok. Belirtileri tarihle kaydetmek hekiminize seyri anlatmayı kolaylaştırır.')),
        if (_items.length >= 2) TrendChart(series: [ChartSeries(name: 'Şiddet', points: [for (final e in _items.reversed) SeriesPoint(e.createdAt, (e.data['severity'] as num).toDouble())], color: widget.color)], minY: 0, maxY: 10, decimals: 0, height: 140),
        for (final e in _items.take(8))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, backgroundColor: widget.color.withValues(alpha: 0.15), child: Text('${e.data['severity']}', style: TextStyle(color: widget.color, fontWeight: FontWeight.w800, fontSize: 12))),
            title: Text('${e.data['text']}'),
            subtitle: Text(TrFormat.dateTime(e.createdAt)),
            trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded, size: 18), onPressed: () async {
              await context.repo.deleteEntry(e.id!);
              _load();
            }),
          ),
      ]),
    );
  }
}

/// Araç kartı çerçevesi.
class ToolCard extends StatelessWidget {
  const ToolCard({super.key, required this.title, required this.icon, required this.child, this.color = AppColors.turquoise, this.action, this.onAction, this.subtitle});
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;
  final Color color;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              if (subtitle != null) Text(subtitle!, style: t.textTheme.bodySmall),
            ]),
          ),
          if (action != null) FilledButton.tonalIcon(onPressed: onAction, icon: const Icon(Icons.add_rounded, size: 18), label: Text(action!)),
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}
