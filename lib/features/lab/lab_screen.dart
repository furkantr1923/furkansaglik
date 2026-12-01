import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/pdf_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import '../../data/lab_catalog.dart';

/// Advanced Lab Intelligence — tahlil yükleme (OCR/AI), referans kontrolü, karşılaştırma, grafik ve rapor.
class LabScreen extends StatefulWidget {
  const LabScreen({super.key, this.autoExplainLatest = false});
  final bool autoExplainLatest;
  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  List<LabReport> _reports = [];
  List<LabResult> _latest = [];
  int _v = -1;
  bool _autoDone = false;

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
    final r = await context.repo.labReports();
    final l = await context.repo.latestLabValues();
    if (!mounted) return;
    setState(() {
      _reports = r;
      _latest = l;
    });
    if (widget.autoExplainLatest && !_autoDone && r.isNotEmpty) {
      _autoDone = true;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabReportDetail(reportId: r.first.id!, autoExplain: true)));
    } else if (widget.autoExplainLatest && !_autoDone) {
      _autoDone = true;
      toast(context, 'Kayıtlı tahlil raporu bulunamadı. Önce bir rapor ekleyin.');
    }
  }

  Future<void> _add({bool fromFile = false}) async {
    LabReport? draft;
    String? filePath;
    if (fromFile) {
      if (!await ensureAiConsent(context)) return;
      final s = context.services;
      PickedFile? f;
      try {
        f = await s.files.pickDocument();
      } on FileTooLarge catch (e) {
        toast(context, e.toString(), error: true);
        return;
      }
      if (f == null || !mounted) return;
      filePath = f.path;
      if (f.isImage) {
        final q = FileService.assessQuality(f.bytes);
        if (!q.ok) {
          final go = await confirm(context, title: 'Görüntü kalitesi düşük', message: '${q.issues.join(' ')}\nOkunamayan değerler boş bırakılacak. Yine de devam edilsin mi?', ok: 'Devam et');
          if (!go || !mounted) return;
        }
      }
      showDialog(context: context, barrierDismissible: false, builder: (_) => const AlertDialog(content: BusyOverlay(message: 'Tahlil okunuyor (OCR + AI)…')));
      try {
        final j = await s.healthAi.askJson(
          'Bu laboratuvar raporundaki TÜM test sonuçlarını OKUNDUĞU GİBİ çıkar. Kurallar: '
          '1) Değeri, birimi ve referans aralığını rapordakiyle birebir aktar; laboratuvarın kendi referans aralığını kullan. '
          '2) Okuyamadığın veya emin olmadığın hiçbir alanı TAHMİN ETME; null yaz ve "readable": false yap. '
          '3) Ondalık ayırıcıyı noktaya çevir (5,4 → 5.4). '
          '4) Referans "<5" gibiyse ref_high=5, ">40" gibiyse ref_low=40 yaz; metinselse ref_text kullan. '
          'Biçim: {"lab_name":null,"report_date":"GG.AA.YYYY veya null","category":"Hemogram/Biyokimya/Hormon/İdrar/Diğer",'
          '"results":[{"name":"","value":null,"value_text":null,"unit":null,"ref_low":null,"ref_high":null,"ref_text":null,"readable":true}]}',
          attachments: [AiAttachment(mime: f.isImage ? 'image/jpeg' : f.mime, bytes: f.isImage ? FileService.downscaleForAi(f.bytes, maxSide: 2200) : f.bytes)],
          includeHistory: false,
          task: 'lab_ocr',
        );
        draft = _fromAi(j);
        if (mounted) Navigator.pop(context);
        if (draft.results.isEmpty && mounted) toast(context, 'Belgeden değer okunamadı. Değerleri elle girebilirsiniz.', error: true);
      } on AiException catch (e) {
        if (mounted) {
          Navigator.pop(context);
          await showDialog(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Otomatik okuma yapılamadı'),
              content: Text('${e.userMessage}\n\nDosya kaydedildi; değerleri elle girebilirsiniz.'),
              actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Elle gir'))],
            ),
          );
        }
        draft = LabReport(date: DateTime.now(), filePath: filePath, results: []);
      }
    }
    if (!mounted) return;
    draft ??= LabReport(date: DateTime.now(), results: []);
    draft.filePath ??= filePath;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LabEditScreen(report: draft!, fromAi: fromFile)));
    if (saved == true && mounted) context.read<AppState>().touch();
  }

  LabReport _fromAi(Map<String, dynamic> j) {
    double? d(Object? v) => v is num ? v.toDouble() : (v is String ? TrFormat.parseNum(v) : null);
    final results = <LabResult>[];
    for (final r in (j['results'] as List? ?? []).whereType<Map>()) {
      final name = (r['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final cat = LabCatalog.match(name);
      final readable = r['readable'] != false;
      results.add(LabResult(
        testKey: cat?.key ?? LabCatalog.freeKey(name),
        testName: name,
        value: readable ? d(r['value']) : null,
        valueText: r['value_text'] as String?,
        unit: r['unit'] as String?,
        refLow: d(r['ref_low']),
        refHigh: d(r['ref_high']),
        refText: r['ref_text'] as String?,
        flag: readable ? null : 'bilinmiyor',
      ));
    }
    return LabReport(
      date: TrFormat.parseDate((j['report_date'] as String?) ?? '') ?? DateTime.now(),
      labName: j['lab_name'] as String?,
      category: j['category'] as String?,
      results: results,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Laboratuvar ve Tahlil Merkezi',
      subtitle: 'Advanced Lab Intelligence',
      icon: Icons.science_rounded,
      color: CategoryColors.treatment,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Raporlar'), Tab(text: 'Testler ve geçmiş')]),
      fab: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet(
          context: context,
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.document_scanner_rounded), title: const Text('Fotoğraf veya PDF yükle'), subtitle: const Text('OCR + AI ile değerler okunur, siz onaylarsınız'), onTap: () {
                Navigator.pop(c);
                _add(fromFile: true);
              }),
              ListTile(leading: const Icon(Icons.edit_note_rounded), title: const Text('Elle gir'), onTap: () {
                Navigator.pop(c);
                _add();
              }),
            ]),
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tahlil ekle'),
      ),
      body: TabBarView(controller: _tabs, children: [_reportList(), _testList()]),
    );
  }

  Widget _reportList() {
    if (_reports.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyState(icon: Icons.science_outlined, title: 'Henüz tahlil yok', message: 'Kan, idrar, hormon veya vitamin tahlillerinizi fotoğraf/PDF olarak yükleyin ya da elle girin.', action: 'Tahlil yükle', onAction: () => _add(fromFile: true)),
        const InfoBanner('Değerler laboratuvarın kendi referans aralıklarına göre işaretlenir. Okunamayan değerler tahmin edilmez; boş bırakılır ve sizden istenir.'),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      for (final r in _reports)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabReportDetail(reportId: r.id!))),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.purple.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.biotech_rounded, color: AppColors.purple),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.labName ?? r.category ?? 'Tahlil raporu', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${TrFormat.date(r.date)} • ${r.results.length} değer${r.category != null ? ' • ${r.category}' : ''}'),
                ]),
              ),
              if (r.results.any((x) => x.flag == 'yuksek' || x.flag == 'dusuk'))
                StatusChip('${r.results.where((x) => x.flag == 'yuksek' || x.flag == 'dusuk').length} aralık dışı', color: AppColors.warning)
              else
                const StatusChip('Aralıkta', color: AppColors.success),
            ]),
          ),
        ),
    ]);
  }

  Widget _testList() {
    if (_latest.isEmpty) return const Center(child: Text('Test geçmişi için önce tahlil ekleyin.'));
    final byCat = <String, List<LabResult>>{};
    for (final l in _latest) {
      byCat.putIfAbsent(LabCatalog.byKey(l.testKey)?.category ?? 'Diğer', () => []).add(l);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
      for (final c in LabCatalog.categories.where(byCat.containsKey)) ...[
        SectionTitle(c),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final l in byCat[c]!)
              ListTile(
                title: Text(LabCatalog.byKey(l.testKey)?.name ?? l.testName),
                subtitle: Text('Son: ${TrFormat.date(l.reportDate)}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${l.value == null ? (l.valueText ?? '—') : TrFormat.num(l.value, decimals: 2)} ${l.unit ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  StatusChip.flag(l.flag),
                ]),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabTestHistory(testKey: l.testKey, name: LabCatalog.byKey(l.testKey)?.name ?? l.testName))),
              ),
          ]),
        ),
      ],
    ]);
  }
}

/// Rapor düzenleme / onay ekranı (AI okumasından sonra veya elle giriş).
class LabEditScreen extends StatefulWidget {
  const LabEditScreen({super.key, required this.report, this.fromAi = false});
  final LabReport report;
  final bool fromAi;
  @override
  State<LabEditScreen> createState() => _LabEditScreenState();
}

class _Row {
  _Row(LabResult r)
      : name = TextEditingController(text: r.testName),
        value = TextEditingController(text: r.value == null ? (r.valueText ?? '') : TrFormat.num(r.value, decimals: 3)),
        unit = TextEditingController(text: r.unit ?? LabCatalog.byKey(r.testKey)?.unit ?? ''),
        low = TextEditingController(text: r.refLow == null ? '' : TrFormat.num(r.refLow, decimals: 3)),
        high = TextEditingController(text: r.refHigh == null ? '' : TrFormat.num(r.refHigh, decimals: 3)),
        refText = r.refText,
        unreadable = r.flag == 'bilinmiyor' && r.value == null && (r.valueText ?? '').isEmpty;
  final TextEditingController name, value, unit, low, high;
  String? refText;
  bool unreadable;
}

class _LabEditScreenState extends State<LabEditScreen> {
  late DateTime _date = widget.report.date;
  late final _lab = TextEditingController(text: widget.report.labName);
  late String? _cat = widget.report.category;
  late final List<_Row> _rows = [for (final r in widget.report.results) _Row(r)];

  Future<void> _save() async {
    final results = <LabResult>[];
    for (final r in _rows) {
      final n = r.name.text.trim();
      if (n.isEmpty) continue;
      final v = TrFormat.parseNum(r.value.text);
      final cat = LabCatalog.match(n);
      results.add(LabResult(
        testKey: cat?.key ?? LabCatalog.freeKey(n),
        testName: n,
        value: v,
        valueText: v == null && r.value.text.trim().isNotEmpty ? r.value.text.trim() : null,
        unit: r.unit.text.trim().isEmpty ? null : r.unit.text.trim(),
        refLow: TrFormat.parseNum(r.low.text),
        refHigh: TrFormat.parseNum(r.high.text),
        refText: r.refText,
      ));
    }
    if (results.isEmpty) {
      toast(context, 'En az bir test değeri girin.', error: true);
      return;
    }
    final s = context.services;
    final rep = LabReport(id: widget.report.id, date: _date, labName: _lab.text.trim().isEmpty ? null : _lab.text.trim(), category: _cat, filePath: widget.report.filePath, results: results);
    await s.repo.saveLabReport(rep);
    if (widget.report.filePath != null && widget.report.id == null) {
      await s.repo.saveDocument(HealthDocument(title: 'Tahlil — ${rep.labName ?? TrFormat.date(_date)}', category: 'Tahlil', docDate: _date, filePath: widget.report.filePath!, mime: FileService.mimeOf(widget.report.filePath!)));
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final unreadable = _rows.where((r) => r.unreadable).length;
    return ModuleScaffold(
      title: widget.fromAi ? 'Okunan değerleri onaylayın' : 'Tahlil girişi',
      icon: Icons.fact_check_rounded,
      color: CategoryColors.treatment,
      fab: FloatingActionButton.extended(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Kaydet')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.fromAi)
          InfoBanner(
            'AI/OCR okuması hata içerebilir. Her değeri rapordaki ile karşılaştırın. ${unreadable > 0 ? '$unreadable değer okunamadı ve boş bırakıldı (tahmin edilmedi).' : ''}',
            kind: unreadable > 0 ? BannerKind.warning : BannerKind.info,
          ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: DateTimeField(label: 'Rapor tarihi', value: _date, dateOnly: true, onChanged: (d) => setState(() => _date = d))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _lab, decoration: const InputDecoration(labelText: 'Laboratuvar / kurum'))),
        ]),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: LabCatalog.categories.contains(_cat) ? _cat : null,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: [for (final c in LabCatalog.categories) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (v) => setState(() => _cat = v),
        ),
        const SectionTitle('Test sonuçları'),
        for (var i = 0; i < _rows.length; i++) _rowEditor(i),
        const SizedBox(height: 8),
        Autocomplete<LabTest>(
          displayStringForOption: (t) => t.name,
          optionsBuilder: (v) => v.text.isEmpty ? const Iterable.empty() : LabCatalog.tests.where((t) => TrFormat.fold('${t.name} ${t.aliases.join(' ')}').contains(TrFormat.fold(v.text))),
          onSelected: (t) => setState(() => _rows.add(_Row(LabResult(testKey: t.key, testName: t.name, unit: t.unit)))),
          fieldViewBuilder: (c, ctrl, fn, onSub) => TextField(
            controller: ctrl,
            focusNode: fn,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.add_rounded),
              hintText: 'Test ekle (ör. hemoglobin, TSH, D vitamini)',
              suffixIcon: IconButton(
                tooltip: 'Serbest test ekle',
                icon: const Icon(Icons.playlist_add_rounded),
                onPressed: () {
                  if (ctrl.text.trim().isEmpty) return;
                  setState(() => _rows.add(_Row(LabResult(testKey: LabCatalog.freeKey(ctrl.text), testName: ctrl.text.trim()))));
                  ctrl.clear();
                },
              ),
            ),
          ),
        ),
        const DisclaimerText(text: 'Referans aralığı olarak raporunuzdaki laboratuvar aralığını girin. Aralık yoksa değer "aralık yok" olarak işaretlenir.'),
      ]),
    );
  }

  Widget _rowEditor(int i) {
    final r = _rows[i];
    final v = TrFormat.parseNum(r.value.text);
    final flag = LabResult.computeFlag(v, TrFormat.parseNum(r.low.text), TrFormat.parseNum(r.high.text));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        borderColor: r.unreadable ? AppColors.warning : null,
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(flex: 3, child: TextField(controller: r.name, decoration: const InputDecoration(labelText: 'Test', isDense: true))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: TextField(controller: r.value, onChanged: (_) => setState(() => r.unreadable = false), decoration: InputDecoration(labelText: r.unreadable ? 'Okunamadı — girin' : 'Sonuç', isDense: true))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: TextField(controller: r.unit, decoration: const InputDecoration(labelText: 'Birim', isDense: true))),
            IconButton(onPressed: () => setState(() => _rows.removeAt(i)), icon: const Icon(Icons.close_rounded)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: r.low, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Ref. alt', isDense: true))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: r.high, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Ref. üst', isDense: true))),
            const SizedBox(width: 8),
            StatusChip.flag(flag),
          ]),
          if (r.refText != null) Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(top: 6), child: Text('Rapordaki referans: ${r.refText}', style: const TextStyle(fontSize: 12)))),
        ]),
      ),
    );
  }
}

/// Rapor ayrıntısı: sonuç tablosu, önceki sonuçlarla karşılaştırma, AI açıklaması, PDF.
class LabReportDetail extends StatefulWidget {
  const LabReportDetail({super.key, required this.reportId, this.autoExplain = false});
  final int reportId;
  final bool autoExplain;
  @override
  State<LabReportDetail> createState() => _LabReportDetailState();
}

class _LabReportDetailState extends State<LabReportDetail> {
  LabReport? _r;
  final Map<String, LabResult?> _prev = {};
  bool _busy = false;
  String? _err, _provider;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await context.repo.labReports();
    final r = all.where((e) => e.id == widget.reportId).firstOrNull;
    if (r == null) return;
    for (final x in r.results) {
      final h = await context.repo.labHistory(x.testKey);
      final before = h.where((e) => e.reportDate != null && e.reportDate!.isBefore(r.date)).toList();
      _prev[x.testKey] = before.isEmpty ? null : before.last;
    }
    if (mounted) setState(() => _r = r);
    if (widget.autoExplain && r.aiSummary == null) _explain();
  }

  String _resultsText(LabReport r) => r.results.map((x) {
        final p = _prev[x.testKey];
        return '${x.testName}: ${x.value == null ? (x.valueText ?? 'okunamadı') : TrFormat.num(x.value, decimals: 2)} ${x.unit ?? ''} '
            '(ref ${x.refText ?? '${TrFormat.num(x.refLow)}–${TrFormat.num(x.refHigh)}'}, durum: ${x.flag})'
            '${p != null ? ' — önceki ${TrFormat.num(p.value, decimals: 2)} (${TrFormat.date(p.reportDate)})' : ''}';
      }).join('\n');

  Future<void> _explain() async {
    final r = _r;
    if (r == null) return;
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final s = context.services;
      final res = await s.healthAi.ask(
        'Aşağıdaki ${TrFormat.date(r.date)} tarihli tahlil sonuçlarımı anlaşılır Türkçe ile açıkla. '
        'Önce genel bir özet ver, sonra referans dışı değerleri tek tek ele al (ne anlama gelebilir, olası yaygın nedenler, önceki sonuçla karşılaştırma). '
        'Laboratuvarın verdiği referans aralığını esas al. Teşhis koyma; hangi uzmanlık alanına danışılabileceğini ve hekime sorulabilecek soruları ekle.\n\n${_resultsText(r)}',
        module: 'Laboratuvar',
        includeHistory: s.state.aiShareHistory,
      );
      await s.repo.updateLabSummary(r.id!, res.text);
      setState(() {
        r.aiSummary = res.text;
        _provider = res.provider;
      });
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pdf() async {
    final r = _r!;
    final s = context.services;
    final f = await s.pdf.build(title: 'Laboratuvar Sonuç Raporu', profile: s.state.profile, sections: [
      PdfSection('Rapor bilgisi', paragraphs: ['Tarih: ${TrFormat.date(r.date)}${r.labName != null ? ' • Laboratuvar: ${r.labName}' : ''}${r.category != null ? ' • ${r.category}' : ''}']),
      PdfSection('Sonuçlar', table: [
        ['Test', 'Sonuç', 'Birim', 'Referans', 'Durum', 'Önceki'],
        for (final x in r.results)
          [
            x.testName,
            x.value == null ? (x.valueText ?? '—') : TrFormat.num(x.value, decimals: 2),
            x.unit ?? '',
            x.refText ?? '${TrFormat.num(x.refLow)}–${TrFormat.num(x.refHigh)}',
            switch (x.flag) { 'yuksek' => 'Yüksek', 'dusuk' => 'Düşük', 'normal' => 'Aralıkta', _ => 'Aralık yok' },
            _prev[x.testKey] == null ? '' : '${TrFormat.num(_prev[x.testKey]!.value, decimals: 2)} (${TrFormat.date(_prev[x.testKey]!.reportDate)})',
          ],
      ]),
      if (r.aiSummary != null) PdfSection('Yapay zekâ açıklaması (bilgilendirme amaçlı)', paragraphs: r.aiSummary!.replaceAll('**', '').split('\n').where((l) => l.trim().isNotEmpty).toList()),
    ]);
    await s.files.share(f.path, text: 'Tahlil raporum');
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final t = Theme.of(context);
    return ModuleScaffold(
      title: r?.labName ?? 'Tahlil raporu',
      subtitle: r == null ? null : TrFormat.date(r.date),
      icon: Icons.biotech_rounded,
      color: AppColors.purple,
      actions: [
        if (r?.filePath != null) IconButton(tooltip: 'Orijinal belge', onPressed: () => context.services.files.open(r!.filePath!), icon: const Icon(Icons.open_in_new_rounded)),
        IconButton(tooltip: 'Düzenle', onPressed: r == null ? null : () async {
          final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LabEditScreen(report: r)));
          if (ok == true) {
            _load();
            if (mounted) context.read<AppState>().touch();
          }
        }, icon: const Icon(Icons.edit_rounded)),
        IconButton(tooltip: 'Doktor için PDF', onPressed: r == null ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_rounded)),
        IconButton(
          tooltip: 'Sil',
          onPressed: r == null
              ? null
              : () async {
                  if (!await confirm(context, title: 'Rapor silinsin mi?', message: 'Rapor ve tüm değerleri silinecek.', ok: 'Sil', danger: true)) return;
                  await context.repo.deleteLabReport(r.id!);
                  if (!mounted) return;
                  context.read<AppState>().touch();
                  Navigator.pop(context);
                },
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
      body: r == null
          ? const Center(child: CircularProgressIndicator())
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (final x in r.results)
                    ListTile(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabTestHistory(testKey: x.testKey, name: x.testName))),
                      title: Text(x.testName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text([
                        'Ref: ${x.refText ?? '${TrFormat.num(x.refLow)}–${TrFormat.num(x.refHigh)}'}',
                        if (_prev[x.testKey] != null) 'Önceki: ${TrFormat.num(_prev[x.testKey]!.value, decimals: 2)} (${TrFormat.date(_prev[x.testKey]!.reportDate)})',
                      ].join(' • ')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (_prev[x.testKey]?.value != null && x.value != null)
                          Icon(x.value! > _prev[x.testKey]!.value! ? Icons.trending_up_rounded : x.value! < _prev[x.testKey]!.value! ? Icons.trending_down_rounded : Icons.trending_flat_rounded, size: 18),
                        const SizedBox(width: 6),
                        Text('${x.value == null ? (x.valueText ?? '—') : TrFormat.num(x.value, decimals: 2)} ${x.unit ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        StatusChip.flag(x.flag),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 14),
              if (r.aiSummary != null)
                AiAnswerCard(text: r.aiSummary!, provider: _provider, title: 'Tahlil açıklaması')
              else
                FilledButton.icon(onPressed: _busy ? null : _explain, icon: const Icon(Icons.auto_awesome_rounded), label: Text(_busy ? 'Açıklanıyor…' : 'AI ile açıkla')),
              if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: BusyOverlay(message: 'Sonuçlar değerlendiriliyor…')),
              if (_err != null) Padding(padding: const EdgeInsets.only(top: 12), child: InfoBanner(_err!, kind: BannerKind.warning)),
              if (r.aiSummary != null) Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _busy ? null : _explain, icon: const Icon(Icons.refresh_rounded), label: const Text('Yeniden açıkla'))),
              Text('Değerler laboratuvarın kendi referans aralıklarıyla karşılaştırılmıştır.', style: t.textTheme.bodySmall),
            ]),
    );
  }
}

/// Bir testin tarihsel grafiği ve tüm değerleri.
class LabTestHistory extends StatelessWidget {
  const LabTestHistory({super.key, required this.testKey, required this.name});
  final String testKey, name;

  @override
  Widget build(BuildContext context) {
    final info = LabCatalog.byKey(testKey);
    return ModuleScaffold(
      title: info?.name ?? name,
      subtitle: info?.category,
      icon: Icons.timeline_rounded,
      color: AppColors.purple,
      body: FutureBuilder<List<LabResult>>(
        future: context.repo.labHistory(testKey),
        builder: (c, snap) {
          final h = snap.data ?? [];
          final pts = [for (final x in h) if (x.value != null && x.reportDate != null) SeriesPoint(x.reportDate!, x.value!)];
          final last = h.isEmpty ? null : h.last;
          final units = h.map((e) => e.unit).whereType<String>().toSet();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (info != null) InfoBanner(info.about),
            if (units.length > 1) ...[
              const SizedBox(height: 10),
              InfoBanner('Bu test farklı laboratuvarlarda farklı birimlerle ölçülmüş (${units.join(', ')}). Grafik karşılaştırması yanıltıcı olabilir.', kind: BannerKind.warning),
            ],
            const SizedBox(height: 12),
            AppCard(child: TrendChart(series: [ChartSeries(name: info?.name ?? name, points: pts, color: AppColors.purple)], refLow: last?.refLow, refHigh: last?.refHigh, unit: last?.unit ?? '', decimals: 2, height: 240)),
            const SizedBox(height: 4),
            if (last?.refLow != null || last?.refHigh != null) const Text('Yeşil bant: son raporun referans aralığı', style: TextStyle(fontSize: 12)),
            const SectionTitle('Tüm sonuçlar'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final x in h.reversed)
                  ListTile(
                    title: Text('${x.value == null ? (x.valueText ?? '—') : TrFormat.num(x.value, decimals: 2)} ${x.unit ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${TrFormat.date(x.reportDate)} • Ref: ${x.refText ?? '${TrFormat.num(x.refLow)}–${TrFormat.num(x.refHigh)}'}'),
                    trailing: StatusChip.flag(x.flag),
                  ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
