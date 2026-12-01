import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';
import '../registry.dart';

/// Genetik ve DNA bölümü: rapor arşivi, varyant listesi, sade açıklama, aile öyküsü bağlantısı, genetik danışmanlık notları.
/// Uygulama genetik test YAPMAZ; yalnızca kullanıcının yüklediği gerçek raporları düzenler ve açıklar.
class GeneticsScreen extends StatefulWidget {
  const GeneticsScreen({super.key});
  @override
  State<GeneticsScreen> createState() => _GeneticsScreenState();
}

class GeneticVariant {
  GeneticVariant({required this.gene, this.variant = '', this.zygosity = '', this.classification = '', this.condition = ''});
  String gene, variant, zygosity, classification, condition;

  Map<String, String> toJson() => {'gene': gene, 'variant': variant, 'zygosity': zygosity, 'classification': classification, 'condition': condition};
  static GeneticVariant fromJson(Map<String, dynamic> j) => GeneticVariant(
        gene: '${j['gene'] ?? ''}',
        variant: '${j['variant'] ?? ''}',
        zygosity: '${j['zygosity'] ?? ''}',
        classification: '${j['classification'] ?? ''}',
        condition: '${j['condition'] ?? ''}',
      );

  /// ACMG sınıflandırmasının Türkçe karşılığı ve rengi.
  (String, Color) get classLabel {
    final c = TrFormat.fold(classification);
    if (c.contains('likely pathogenic') || c.contains('olasi patojenik')) return ('Olası patojenik', AppColors.orange);
    if (c.contains('pathogenic') || c.contains('patojenik')) return ('Patojenik', AppColors.danger);
    if (c.contains('uncertain') || c.contains('vus') || c.contains('belirsiz')) return ('Önemi belirsiz (VUS)', AppColors.warning);
    if (c.contains('likely benign') || c.contains('olasi benign')) return ('Olası benign', AppColors.success);
    if (c.contains('benign')) return ('Benign', AppColors.success);
    return (classification.isEmpty ? 'Sınıflandırma yok' : classification, AppColors.info);
  }
}

const geneticTestTypes = ['Tek gen testi', 'Gen paneli', 'Tüm ekzom (WES)', 'Tüm genom (WGS)', 'Kromozom analizi (karyotip)', 'Mikrodizin (aCGH)', 'Farmakogenetik', 'Taşıyıcılık taraması', 'Ticari DNA testi', 'Diğer'];

class _GeneticsScreenState extends State<GeneticsScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  List<Map<String, Object?>> _reports = [];
  List<Condition> _family = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await context.repo.geneticReports();
    final f = await context.repo.conditions('aile');
    if (mounted) {
      setState(() {
        _reports = r;
        _family = f;
      });
    }
  }

  Future<void> _open(Map<String, Object?>? r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GeneticReportDetail(row: r)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Genetik ve DNA',
      subtitle: 'Rapor arşivi • açıklama • aile öyküsü',
      icon: Icons.biotech_rounded,
      color: CategoryColors.imaging,
      scrollable: false,
      bottom: TabBar(controller: _tabs, isScrollable: true, tabs: const [Tab(text: 'Raporlarım'), Tab(text: 'Aile öyküsü'), Tab(text: 'Genetik danışmanlık')]),
      fab: FloatingActionButton.extended(onPressed: () => _open(null), icon: const Icon(Icons.add_rounded), label: const Text('Rapor ekle')),
      body: TabBarView(controller: _tabs, children: [
        ListView(padding: const EdgeInsets.only(top: 12, bottom: 96), children: [
          const InfoBanner(
            'Bu uygulama genetik test yapmaz ve test yapılmadan genetik sonuç üretmez. Yalnızca laboratuvardan aldığınız raporu arşivler ve içindeki terimleri sade dille açıklar. '
            'Patojenik/olası patojenik bir sonuç varsa mutlaka Tıbbi Genetik uzmanı ile görüşün.',
            kind: BannerKind.warning,
          ),
          const SizedBox(height: 12),
          if (_reports.isEmpty)
            const EmptyState(icon: Icons.biotech_outlined, title: 'Genetik rapor yok', message: 'Genetik test raporunuzu (PDF/fotoğraf) yükleyin; varyant tablosu çıkarılır ve açıklanır.'),
          for (final r in _reports) _reportCard(r),
        ]),
        _familyTab(),
        _counselingTab(),
      ]),
    );
  }

  Widget _reportCard(Map<String, Object?> r) {
    final vs = r['variants'] == null ? <GeneticVariant>[] : (jsonDecode(r['variants'] as String) as List).map((e) => GeneticVariant.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    final hasPath = vs.any((v) => v.classLabel.$1.contains('atojenik'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: () => _open(r),
        child: Row(children: [
          Icon(Icons.biotech_rounded, color: hasPath ? AppColors.danger : CategoryColors.imaging),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r['title'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                [if (r['lab'] != null && (r['lab'] as String).isNotEmpty) r['lab'], if (r['date'] != null) TrFormat.date(DateTime.parse(r['date'] as String)), '${vs.length} varyant'].join(' • '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ]),
          ),
          if (hasPath) const StatusChip('Uzman görüşü', color: AppColors.danger),
          const Icon(Icons.chevron_right_rounded),
        ]),
      ),
    );
  }

  Widget _familyTab() {
    return ListView(padding: const EdgeInsets.only(top: 12, bottom: 96), children: [
      const InfoBanner('Aile öyküsü, kalıtsal risk değerlendirmesinde genetik testten bile önce gelen en önemli bilgidir. Birinci derece akrabalarda (anne, baba, kardeş, çocuk) erken yaşta görülen hastalıkları kaydedin.'),
      const SizedBox(height: 12),
      if (_family.isEmpty)
        EmptyState(icon: Icons.family_restroom_rounded, title: 'Aile öyküsü kaydı yok', message: 'Sağlık Profili > Aile öyküsü bölümünden ekleyebilirsiniz.'),
      for (final c in _family)
        ListTile(
          leading: const Icon(Icons.family_restroom_rounded),
          title: Text(c.name),
          subtitle: Text([if (c.relation?.isNotEmpty == true) c.relation!, if (c.detail?.isNotEmpty == true) c.detail!].join(' • ')),
        ),
      const SizedBox(height: 8),
      FilledButton.tonalIcon(onPressed: () => ModuleRegistry.open(context, 'profile'), icon: const Icon(Icons.edit_rounded), label: const Text('Aile öyküsünü düzenle')),
      const SectionTitle('Kalıtsal risk için dikkat çeken işaretler'),
      for (final s in const [
        'Aynı tarafta 2 veya daha fazla birinci/ikinci derece akrabada aynı tür kanser',
        '50 yaşından önce meme veya kolon kanseri; herhangi bir yaşta yumurtalık, pankreas veya erkek meme kanseri',
        'Erkekte 55, kadında 65 yaşından önce kalp krizi veya ani kardiyak ölüm',
        'Ailede bilinen bir genetik varyant (ör. BRCA1/2, Lynch sendromu genleri)',
        'Akraba evliliği ve ailede tekrarlayan çocukluk çağı hastalıkları',
        'Çok yüksek LDL kolesterol (ör. ≥190 mg/dL) — ailesel hiperkolesterolemi şüphesi',
      ])
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(s))])),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: () => showAskAi(context,
            module: 'Genetik',
            initial: 'Aile öykümü değerlendir: hangi durumlarda genetik danışmanlık almam önerilir? Kesin risk yüzdesi verme.',
            extra: ['Aile öyküsü: ${_family.map((c) => '${c.name} (${c.relation ?? '?'})').join(', ')}']),
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Aile öykümü Furkan AI ile değerlendir'),
      ),
      const SourceList([
        SourceRef('NCI — Genetic Testing for Inherited Cancer Risk', 'https://www.cancer.gov/about-cancer/causes-prevention/genetics/genetic-testing-fact-sheet'),
        SourceRef('CDC — Family Health History', 'https://www.cdc.gov/genomics-and-health/family-health-history/'),
      ]),
    ]);
  }

  Widget _counselingTab() {
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.only(top: 12, bottom: 96), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Genetik danışmanlık nedir?', style: t.textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text('Tıbbi Genetik uzmanının; aile öykünüzü, test seçeneklerini, sonuçların anlamını ve sizin ve akrabalarınız için olası sonuçlarını açıkladığı görüşmedir. '
              'Türkiye\'de üniversite ve eğitim-araştırma hastanelerinin "Tıbbi Genetik" polikliniklerinden randevu alınabilir.'),
        ]),
      ),
      const SectionTitle('Sonuç türlerini anlamak (ACMG)'),
      for (final (l, c, d) in const [
        ('Patojenik', AppColors.danger, 'Hastalıkla ilişkisi güçlü kanıtlarla gösterilmiş varyant. Takip/önlem planı uzmanla yapılmalı.'),
        ('Olası patojenik', AppColors.orange, 'Hastalık nedeni olma olasılığı yüksek (>%90). Klinik olarak genellikle patojenik gibi ele alınır.'),
        ('Önemi belirsiz (VUS)', AppColors.warning, 'Mevcut bilgiyle anlamı bilinmiyor. Tek başına tedavi/ameliyat kararı için kullanılmaz; zamanla yeniden sınıflandırılabilir.'),
        ('Olası benign / Benign', AppColors.success, 'Hastalıkla ilişkili olmadığı düşünülen, genellikle toplumda sık görülen varyant.'),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            borderColor: c.withValues(alpha: 0.5),
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.circle, size: 12, color: c),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: const TextStyle(fontWeight: FontWeight.w700)), Text(d)])),
            ]),
          ),
        ),
      const SectionTitle('Görüşmeye hazırlık listesi'),
      for (final s in const [
        'Üç kuşak aile ağacı: kimde hangi hastalık, kaç yaşında tanı aldı',
        'Varsa akrabaların genetik test raporlarının kopyası',
        'Kendi tanılarınız, patoloji raporlarınız',
        'Sorularınız: Test akrabalarımı nasıl etkiler? Sonuç sigortamı/işimi etkiler mi? Hangi takip programı uygun?',
      ])
        CheckboxListTile(value: false, onChanged: null, dense: true, controlAffinity: ListTileControlAffinity.leading, title: Text(s)),
      const InfoBanner('Ticari (doğrudan tüketiciye) DNA testleri genellikle sınırlı sayıda varyantı inceler ve klinik tanı testi yerine geçmez. Bu testlerde "negatif" sonuç riskin olmadığı anlamına gelmez.', kind: BannerKind.warning),
      const SourceList([
        SourceRef('ACMG/AMP 2015 — Varyant yorumlama standartları (Richards ve ark.)', 'https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4544753/'),
        SourceRef('MedlinePlus Genetics — Genetic Counseling', 'https://medlineplus.gov/genetics/understanding/consult/'),
        SourceRef('ClinVar (NCBI)', 'https://www.ncbi.nlm.nih.gov/clinvar/'),
      ]),
    ]);
  }
}

class GeneticReportDetail extends StatefulWidget {
  const GeneticReportDetail({super.key, this.row});
  final Map<String, Object?>? row;
  @override
  State<GeneticReportDetail> createState() => _GeneticReportDetailState();
}

class _GeneticReportDetailState extends State<GeneticReportDetail> {
  late int? _id = widget.row?['id'] as int?;
  late final _title = TextEditingController(text: widget.row?['title'] as String? ?? '');
  late final _lab = TextEditingController(text: widget.row?['lab'] as String? ?? '');
  late final _note = TextEditingController(text: widget.row?['note'] as String? ?? '');
  late DateTime _date = widget.row?['date'] == null ? DateTime.now() : DateTime.parse(widget.row!['date'] as String);
  late String? _file = widget.row?['file_path'] as String?;
  late String? _ai = widget.row?['ai_explanation'] as String?;
  late List<GeneticVariant> _vs = widget.row?['variants'] == null
      ? []
      : (jsonDecode(widget.row!['variants'] as String) as List).map((e) => GeneticVariant.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  String _type = geneticTestTypes.first;
  bool _busy = false;
  String? _err;

  Future<void> _save({bool pop = true}) async {
    if (_title.text.trim().isEmpty) _title.text = _type;
    _id = await context.repo.saveGenetic({
      'id': _id,
      'title': _title.text.trim(),
      'lab': _lab.text.trim(),
      'date': TrFormat.isoDate(_date),
      'file_path': _file,
      'variants': jsonEncode(_vs.map((v) => v.toJson()).toList()),
      'ai_explanation': _ai,
      'note': _note.text.trim(),
    });
    if (pop && mounted) Navigator.pop(context);
  }

  Future<void> _importFromReport() async {
    final s = context.services;
    PickedFile? f;
    try {
      f = await s.files.pickDocument();
    } on FileTooLarge catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
      return;
    }
    if (f == null || !mounted) return;
    setState(() => _file = f!.path);
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final j = await s.healthAi.askJson(
        'Bu bir genetik test raporudur. Raporda AÇIKÇA YAZAN bilgileri çıkar; raporda olmayan hiçbir varyant/sınıflandırma ekleme, okunamayanı boş bırak. '
        'Biçim: {"title":"test adı","lab":"laboratuvar","date":"GG.AA.YYYY veya null","variants":[{"gene":"","variant":"HGVS (c./p.)","zygosity":"heterozigot/homozigot/hemizigot","classification":"ACMG sınıfı raporda yazdığı gibi","condition":"ilişkili hastalık"}],"no_variant_found":false}',
        attachments: [AiAttachment(mime: f.isImage ? 'image/jpeg' : f.mime, bytes: f.isImage ? FileService.downscaleForAi(f.bytes, maxSide: 2400) : f.bytes)],
        includeHistory: false,
        task: 'document',
      );
      setState(() {
        if ((j['title'] as String?)?.isNotEmpty == true) _title.text = j['title'] as String;
        if ((j['lab'] as String?)?.isNotEmpty == true) _lab.text = j['lab'] as String;
        final d = TrFormat.parseDate((j['date'] as String?) ?? '');
        if (d != null) _date = d;
        _vs = (j['variants'] as List? ?? []).whereType<Map>().map((e) => GeneticVariant.fromJson(Map<String, dynamic>.from(e))).where((v) => v.gene.trim().isNotEmpty).toList();
      });
      if (mounted) {
        toast(context, _vs.isEmpty ? 'Raporda varyant bulunamadı veya okunamadı. Gerekirse elle ekleyin.' : '${_vs.length} varyant çıkarıldı — lütfen raporla karşılaştırarak kontrol edin.');
      }
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _explain() async {
    if (_vs.isEmpty && _note.text.trim().isEmpty) {
      toast(context, 'Açıklama için en az bir varyant veya rapor notu girin.', error: true);
      return;
    }
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final list = _vs.map((v) => '- ${v.gene} ${v.variant} (${v.zygosity}) — ${v.classification} — ${v.condition}').join('\n');
      final r = await context.services.healthAi.ask(
        'Genetik raporumdaki sonuçları sade Türkçe ile açıkla. Her varyant için: genin görevi, sınıflandırmanın anlamı, zigotluğun anlamı, kalıtım şekli hakkında genel bilgi. '
        'VUS için tedavi kararı verilmemesi gerektiğini belirt. Kesin risk yüzdesi verme, tanı koyma. Akrabalar için ne anlama gelebileceğini genel olarak anlat ve Tıbbi Genetik uzmanına yönlendir. '
        'Sonunda doktora sorulacak 5 soru ekle.\nTest: ${_title.text} ($_type)\nVaryantlar:\n$list\nNot: ${_note.text}',
        module: 'Genetik',
        includeHistory: false,
      );
      setState(() => _ai = r.text);
      await _save(pop: false);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editVariant([GeneticVariant? v]) async {
    final gene = TextEditingController(text: v?.gene), variant = TextEditingController(text: v?.variant), cond = TextEditingController(text: v?.condition);
    var zyg = v?.zygosity ?? 'heterozigot', cls = v?.classification ?? 'Önemi belirsiz (VUS)';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(v == null ? 'Varyant ekle' : 'Varyantı düzenle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: gene, decoration: const InputDecoration(labelText: 'Gen (ör. BRCA2)')),
              const SizedBox(height: 8),
              TextField(controller: variant, decoration: const InputDecoration(labelText: 'Varyant (ör. c.5946delT)')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: ['heterozigot', 'homozigot', 'hemizigot', 'bilinmiyor'].contains(zyg) ? zyg : 'bilinmiyor',
                decoration: const InputDecoration(labelText: 'Zigotluk'),
                items: [for (final z in const ['heterozigot', 'homozigot', 'hemizigot', 'bilinmiyor']) DropdownMenuItem(value: z, child: Text(z))],
                onChanged: (x) => set(() => zyg = x ?? zyg),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: const ['Patojenik', 'Olası patojenik', 'Önemi belirsiz (VUS)', 'Olası benign', 'Benign'].contains(cls) ? cls : 'Önemi belirsiz (VUS)',
                decoration: const InputDecoration(labelText: 'Sınıflandırma (raporda yazan)'),
                items: [for (final z in const ['Patojenik', 'Olası patojenik', 'Önemi belirsiz (VUS)', 'Olası benign', 'Benign']) DropdownMenuItem(value: z, child: Text(z))],
                onChanged: (x) => set(() => cls = x ?? cls),
              ),
              const SizedBox(height: 8),
              TextField(controller: cond, decoration: const InputDecoration(labelText: 'İlişkili durum (isteğe bağlı)')),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Tamam'))],
        ),
      ),
    );
    if (ok != true || gene.text.trim().isEmpty) return;
    setState(() {
      final nv = GeneticVariant(gene: gene.text.trim().toUpperCase(), variant: variant.text.trim(), zygosity: zyg, classification: cls, condition: cond.text.trim());
      if (v == null) {
        _vs = [..._vs, nv];
      } else {
        _vs = [for (final x in _vs) identical(x, v) ? nv : x];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: _id == null ? 'Yeni genetik rapor' : 'Genetik rapor',
      icon: Icons.biotech_rounded,
      color: CategoryColors.imaging,
      actions: [
        if (_id != null)
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: 'Sil',
            onPressed: () async {
              if (!await confirm(context, title: 'Rapor silinsin mi?', message: 'Bu genetik rapor kaydı ve dosyası cihazdan silinir.', danger: true, ok: 'Sil')) return;
              if (!context.mounted) return;
              if (_file != null) await context.services.files.deleteStored(_file!);
              if (!context.mounted) return;
              await context.repo.deleteGenetic(_id!);
              if (context.mounted) Navigator.pop(context);
            },
          ),
        TextButton(onPressed: _save, child: const Text('Kaydet')),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.tonalIcon(onPressed: _busy ? null : _importFromReport, icon: const Icon(Icons.document_scanner_rounded), label: Text(_file == null ? 'Rapor dosyası yükle ve oku' : 'Rapor dosyasını değiştir / yeniden oku')),
        if (_file != null)
          TextButton.icon(onPressed: () => context.services.files.open(_file!), icon: const Icon(Icons.open_in_new_rounded), label: const Text('Orijinal raporu aç')),
        const SizedBox(height: 8),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Test adı')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Test türü'),
              items: [for (final t in geneticTestTypes) DropdownMenuItem(value: t, child: Text(t))],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 8),
            TextField(controller: _lab, decoration: const InputDecoration(labelText: 'Laboratuvar')),
            const SizedBox(height: 8),
            DateTimeField(label: 'Rapor tarihi', value: _date, dateOnly: true, onChanged: (d) => setState(() => _date = d)),
          ]),
        ),
        SectionTitle('Varyantlar (${_vs.length})', action: '+ Ekle', onAction: () => _editVariant()),
        if (_vs.isEmpty) const Text('Varyant yok. Raporunuzda "varyant saptanmadı" yazıyorsa bu alan boş kalabilir.'),
        for (final v in _vs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              borderColor: v.classLabel.$2.withValues(alpha: 0.5),
              onTap: () => _editVariant(v),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${v.gene}  ${v.variant}', style: const TextStyle(fontWeight: FontWeight.w800, fontFamily: 'monospace')),
                    Text([v.zygosity, if (v.condition.isNotEmpty) v.condition].join(' • '), style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
                StatusChip(v.classLabel.$1, color: v.classLabel.$2),
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _vs = [..._vs]..remove(v))),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        TextField(controller: _note, minLines: 2, maxLines: 6, decoration: const InputDecoration(labelText: 'Notlarım / genetik danışmanlık notları')),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _busy ? null : _explain, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('Sonuçları sade dille açıkla')),
        const SizedBox(height: 12),
        if (_busy) const BusyOverlay(message: 'Furkan AI çalışıyor…'),
        if (_err != null) InfoBanner(_err!, kind: BannerKind.danger),
        if (_ai != null) AiAnswerCard(text: _ai!, title: 'Genetik rapor açıklaması'),
        const DisclaimerText(text: 'Genetik sonuçların klinik yorumu ve aile bireylerine yönelik öneriler yalnızca Tıbbi Genetik uzmanı tarafından yapılmalıdır.'),
      ]),
    );
  }
}
