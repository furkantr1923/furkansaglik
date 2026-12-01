import 'package:flutter/material.dart';

import '../../core/db/repository.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/academy_content.dart';
import '../../data/lab_catalog.dart';
import '../../data/metrics.dart';
import '../registry.dart';

class SearchHit {
  SearchHit(this.title, this.subtitle, this.icon, this.color, this.module, {this.date});
  final String title, subtitle;
  final IconData icon;
  final Color color;
  final String module;
  final DateTime? date;
}

/// Akıllı arama: modüller, ilaçlar, tahliller, belgeler, profil kayıtları, randevular, dersler.
class SearchEngine {
  SearchEngine(this.repo);
  final HealthRepository repo;

  Future<List<SearchHit>> search(String query) async {
    final q = TrFormat.fold(query.trim());
    if (q.length < 2) return [];
    bool m(String? s) => s != null && TrFormat.fold(s).contains(q);
    final hits = <SearchHit>[];
    for (final mod in ModuleRegistry.modules) {
      if (m(mod.title) || m(mod.subtitle) || mod.keywords.any(m)) {
        hits.add(SearchHit(mod.title, 'Modül • ${mod.subtitle}', mod.icon, ModuleRegistry.colorOf(mod), mod.key));
      }
    }
    for (final x in await repo.medications()) {
      if (m(x.name) || m(x.activeIngredient) || m(x.notes)) hits.add(SearchHit(x.name, 'İlaç • ${[x.strength, x.doseText].whereType<String>().join(' • ')}', Icons.medication_rounded, AppColors.danger, 'meds'));
    }
    for (final r in await repo.labReports()) {
      for (final l in r.results) {
        final name = LabCatalog.byKey(l.testKey)?.name ?? l.testName;
        if (m(name) || m(l.testName)) {
          hits.add(SearchHit('$name: ${l.value == null ? (l.valueText ?? '') : TrFormat.num(l.value, decimals: 2)} ${l.unit ?? ''}', 'Tahlil • ${TrFormat.date(r.date)}${r.labName != null ? ' • ${r.labName}' : ''}', Icons.science_rounded, AppColors.purple, 'lab', date: r.date));
        }
      }
      if (m(r.labName) || m(r.note) || m(r.aiSummary)) hits.add(SearchHit(r.labName ?? 'Tahlil raporu', 'Rapor • ${TrFormat.date(r.date)}', Icons.description_rounded, AppColors.purple, 'lab', date: r.date));
    }
    for (final d in await repo.documents()) {
      if (m(d.title) || m(d.category) || m(d.ocrText) || m(d.aiSummary) || d.tags.any(m)) {
        hits.add(SearchHit(d.title, 'Belge • ${d.category} • ${TrFormat.date(d.docDate ?? d.createdAt)}', Icons.folder_rounded, AppColors.info, 'vault', date: d.docDate));
      }
    }
    for (final c in await repo.conditions()) {
      if (m(c.name) || m(c.detail)) hits.add(SearchHit(c.name, 'Sağlık profili • ${c.kind}', Icons.account_circle_rounded, AppColors.turquoise, 'profile'));
    }
    for (final a in await repo.appointments()) {
      if (m(a.title) || m(a.doctor) || m(a.specialty) || m(a.place)) hits.add(SearchHit(a.title, 'Randevu • ${TrFormat.dateTime(a.dateTime)}', Icons.event_rounded, AppColors.info, 'appointment', date: a.dateTime));
    }
    for (final im in await repo.imagingStudies()) {
      if (m(im['title'] as String?) || m(im['modality'] as String?) || m(im['body_part'] as String?) || m(im['report_text'] as String?)) {
        hits.add(SearchHit((im['title'] as String?) ?? (im['modality'] as String), 'Görüntüleme • ${im['modality']}', Icons.document_scanner_rounded, AppColors.navy3, 'radiology'));
      }
    }
    for (final metric in Metrics.all) {
      if (m(metric.label)) {
        final l = await repo.latest(metric.key);
        if (l != null) hits.add(SearchHit('${metric.label}: ${TrFormat.num(l.value, decimals: metric.decimals)}${l.value2 != null ? '/${l.value2!.round()}' : ''} ${metric.unit}', 'Son ölçüm • ${TrFormat.dateTime(l.at)}', metric.icon, metric.color, 'vitals', date: l.at));
      }
    }
    for (final les in AcademyContent.lessons) {
      if (m(les.title) || m(les.summary) || les.tags.any(m)) hits.add(SearchHit(les.title, 'Tıp Akademisi dersi • ${les.category}', Icons.school_rounded, AppColors.pink, 'academy'));
    }
    final memo = await repo.memory();
    for (final e in memo) {
      if (m(e['fact'] as String?)) hits.add(SearchHit(e['fact'] as String, 'AI sağlık hafızası', Icons.psychology_alt_rounded, AppColors.purple, 'ai'));
    }
    return hits;
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initial = ''});
  final String initial;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _c = TextEditingController(text: widget.initial);
  List<SearchHit> _hits = [];
  bool _busy = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initial.isNotEmpty) _run(widget.initial);
  }

  Future<void> _run(String q) async {
    final my = ++_seq;
    setState(() => _busy = true);
    final r = await SearchEngine(context.repo).search(q);
    if (mounted && my == _seq) {
      setState(() {
      _hits = r;
      _busy = false;
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Akıllı arama',
      icon: Icons.manage_search_rounded,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _c,
          autofocus: true,
          onChanged: _run,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'İlaç, tahlil, belge, ölçüm, modül, ders…'),
        ),
        const SizedBox(height: 12),
        if (_busy) const LinearProgressIndicator(),
        if (!_busy && _c.text.trim().length >= 2 && _hits.isEmpty) const EmptyState(icon: Icons.search_off_rounded, title: 'Sonuç bulunamadı'),
        for (final h in _hits)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: 2),
              onTap: () => ModuleRegistry.open(context, h.module),
              child: ListTile(leading: Icon(h.icon, color: h.color), title: Text(h.title, maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text(h.subtitle), trailing: const Icon(Icons.chevron_right_rounded)),
            ),
          ),
      ]),
    );
  }
}
