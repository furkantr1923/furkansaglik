import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/ai/ai_service.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';

/// Smart Medical Vault — yerel belge arşivi, otomatik tanıma (OCR + AI), akıllı arama, eşleştirme.
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});
  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  static const categories = ['Tahlil', 'Reçete', 'Epikriz', 'Radyoloji raporu', 'Doktor raporu', 'Aşı kartı', 'Genetik', 'Sigorta / fatura', 'Diğer'];
  List<HealthDocument> _docs = [];
  String? _cat;
  String _q = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await context.repo.documents();
    if (mounted) setState(() => _docs = d);
  }

  List<HealthDocument> get _filtered {
    final q = TrFormat.fold(_q);
    return _docs.where((d) {
      if (_cat != null && d.category != _cat) return false;
      if (q.isEmpty) return true;
      return TrFormat.fold('${d.title} ${d.category} ${d.ocrText ?? ''} ${d.aiSummary ?? ''} ${d.tags.join(' ')}').contains(q);
    }).toList();
  }

  Future<void> _upload() async {
    final s = context.services;
    PickedFile? f;
    try {
      f = await s.files.pickDocument();
    } on FileTooLarge catch (e) {
      toast(context, e.toString(), error: true);
      return;
    }
    if (f == null || !mounted) return;
    var doc = HealthDocument(title: f.name.replaceAll(RegExp(r'\.[^.]+$'), ''), category: 'Diğer', filePath: f.path, mime: f.mime, docDate: DateTime.now());
    final auto = s.state.aiConsent || await ensureAiConsent(context);
    if (auto && mounted) {
      setState(() => _busy = true);
      try {
        final j = await s.healthAi.askJson(
          'Bu sağlık belgesini tanı. Belgedeki metni OCR ile çıkar (okunamayan yerleri [okunamadı] olarak işaretle, tahmin etme). '
          'Kategori şu listeden biri olmalı: ${categories.join(', ')}. Tarih belgede yazıyorsa GG.AA.YYYY olarak ver, yoksa null. '
          'Biçim: {"title":"kısa başlık","category":"","date":null,"summary":"3-5 cümlelik anlaşılır özet","ocr_text":"","tags":["anahtar kelime"]}',
          attachments: [AiAttachment(mime: f.isImage ? 'image/jpeg' : f.mime, bytes: f.isImage ? FileService.downscaleForAi(f.bytes, maxSide: 2200) : f.bytes)],
          includeHistory: false,
          task: 'document',
        );
        doc = HealthDocument(
          title: (j['title'] as String?)?.trim().isNotEmpty == true ? j['title'] as String : doc.title,
          category: categories.contains(j['category']) ? j['category'] as String : 'Diğer',
          docDate: TrFormat.parseDate((j['date'] as String?) ?? '') ?? doc.docDate,
          filePath: f.path,
          mime: f.mime,
          ocrText: j['ocr_text'] as String?,
          aiSummary: j['summary'] as String?,
          tags: List<String>.from((j['tags'] as List? ?? []).whereType<String>()),
        );
      } on AiException catch (e) {
        if (mounted) toast(context, 'Otomatik tanıma yapılamadı: ${e.userMessage}', error: true);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => DocumentDetail(doc: doc, isNew: true)));
    if (saved != true) await s.files.deleteStored(f.path);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return ModuleScaffold(
      title: 'Tıbbi Belge Kasası',
      subtitle: 'Smart Medical Vault — yerel saklama',
      icon: Icons.folder_special_rounded,
      color: CategoryColors.treatment,
      fab: FloatingActionButton.extended(onPressed: _busy ? null : _upload, icon: const Icon(Icons.upload_file_rounded), label: const Text('Belge yükle')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(onChanged: (v) => setState(() => _q = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Başlık, içerik (OCR), özet veya etikette ara')),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text('Tümü (${_docs.length})'), selected: _cat == null, onSelected: (_) => setState(() => _cat = null))),
            for (final c in categories)
              if (_docs.any((d) => d.category == c)) Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text('$c (${_docs.where((d) => d.category == c).length})'), selected: _cat == c, onSelected: (_) => setState(() => _cat = c))),
          ]),
        ),
        const SizedBox(height: 10),
        if (_busy) const BusyOverlay(message: 'Belge tanınıyor (OCR + AI)…'),
        if (list.isEmpty && !_busy) const EmptyState(icon: Icons.folder_open_rounded, title: 'Belge bulunamadı', message: 'Epikriz, reçete, tahlil ve raporlarınızı PDF veya fotoğraf olarak yükleyin. Dosyalar yalnızca bu cihazda saklanır.'),
        for (final d in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocumentDetail(doc: d)));
                _load();
              },
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 54,
                    height: 54,
                    child: d.isImage
                        ? Image.file(File(d.filePath), fit: BoxFit.cover, cacheWidth: 120, errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported_rounded))
                        : Container(color: AppColors.danger.withValues(alpha: 0.12), child: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.danger)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.title, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${d.category} • ${TrFormat.date(d.docDate ?? d.createdAt)}${d.aiSummary != null ? ' • AI özeti var' : ''}', style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ),
      ]),
    );
  }
}

class DocumentDetail extends StatefulWidget {
  const DocumentDetail({super.key, required this.doc, this.isNew = false});
  final HealthDocument doc;
  final bool isNew;
  @override
  State<DocumentDetail> createState() => _DocumentDetailState();
}

class _DocumentDetailState extends State<DocumentDetail> {
  late final _title = TextEditingController(text: widget.doc.title);
  late String _cat = widget.doc.category;
  late DateTime _date = widget.doc.docDate ?? widget.doc.createdAt;
  late String? _summary = widget.doc.aiSummary;
  bool _busy = false;
  String? _compare, _err;
  List<HealthDocument> _related = [];

  @override
  void initState() {
    super.initState();
    context.repo.documents(category: widget.doc.category).then((l) {
      if (mounted) setState(() => _related = l.where((d) => d.id != widget.doc.id).toList());
    });
  }

  Future<void> _save() async {
    final d = widget.doc
      ..title = _title.text.trim().isEmpty ? widget.doc.title : _title.text.trim()
      ..category = _cat
      ..docDate = _date
      ..aiSummary = _summary;
    await context.repo.saveDocument(d);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _summarize() async {
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final bytes = await File(widget.doc.filePath).readAsBytes();
      final r = await context.services.healthAi.ask(
        'Bu sağlık belgesini anlaşılır Türkçe ile özetle; önemli bulguları, tanı/işlem adlarını ve önerileri madde madde açıkla. Tıbbi terimleri sadeleştir. Okuyamadığın kısımları belirt.',
        attachments: [AiAttachment(mime: widget.doc.isImage ? 'image/jpeg' : (widget.doc.mime ?? 'application/pdf'), bytes: widget.doc.isImage ? FileService.downscaleForAi(bytes, maxSide: 2200) : bytes)],
        module: 'Belge kasası',
        includeHistory: false,
      );
      setState(() => _summary = r.text);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _compareWith(HealthDocument other) async {
    if (!await ensureAiConsent(context)) return;
    final a = other.ocrText ?? other.aiSummary, b = widget.doc.ocrText ?? _summary;
    if (a == null || b == null) {
      toast(context, 'Karşılaştırma için iki belgenin de metni (OCR) veya özeti olmalı. Önce "AI özeti" oluşturun.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await context.services.healthAi.ask(
        'Aynı kategorideki iki sağlık belgesini karşılaştır. Önceki belge (${TrFormat.date(other.docDate ?? other.createdAt)}):\n$a\n\n'
        'Yeni belge (${TrFormat.date(_date)}):\n$b\n\nYeni çıkan, değişen veya düzelen bulguları madde madde belirt. Belirsizlikleri yaz, teşhis koyma.',
        module: 'Belge karşılaştırma',
        includeHistory: false,
      );
      setState(() => _compare = r.text);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.doc;
    final t = Theme.of(context);
    return ModuleScaffold(
      title: widget.isNew ? 'Belgeyi kaydet' : 'Belge',
      icon: Icons.description_rounded,
      color: CategoryColors.treatment,
      actions: [
        IconButton(tooltip: 'Aç', onPressed: () => context.services.files.open(d.filePath), icon: const Icon(Icons.open_in_new_rounded)),
        IconButton(tooltip: 'Paylaş', onPressed: () => context.services.files.share(d.filePath), icon: const Icon(Icons.share_rounded)),
        if (!widget.isNew)
          IconButton(
            tooltip: 'Sil',
            onPressed: () async {
              if (!await confirm(context, title: 'Belge silinsin mi?', message: d.title, ok: 'Sil', danger: true)) return;
              await context.repo.deleteDocument(d.id!);
              await context.services.files.deleteStored(d.filePath);
              if (mounted) Navigator.pop(context, true);
            },
            icon: const Icon(Icons.delete_outline_rounded),
          ),
      ],
      fab: FloatingActionButton.extended(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Kaydet')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (d.isImage)
          ClipRRect(borderRadius: BorderRadius.circular(16), child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 360), child: InteractiveViewer(child: Image.file(File(d.filePath), fit: BoxFit.contain))))
        else
          AppCard(
            onTap: () => context.services.files.open(d.filePath),
            child: const Row(children: [Icon(Icons.picture_as_pdf_rounded, color: AppColors.danger, size: 40), SizedBox(width: 12), Expanded(child: Text('PDF önizleme için dokunun (sistem PDF görüntüleyicisinde açılır).'))]),
          ),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Başlık')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _cat,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: [for (final c in _VaultScreenState.categories) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => _cat = v ?? _cat),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: DateTimeField(label: 'Belge tarihi', value: _date, dateOnly: true, onChanged: (v) => setState(() => _date = v))),
        ]),
        if (d.tags.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, children: [for (final tg in d.tags) Chip(label: Text(tg))])),
        const SizedBox(height: 12),
        if (_summary != null) AiAnswerCard(text: _summary!, title: 'AI belge özeti') else FilledButton.tonalIcon(onPressed: _busy ? null : _summarize, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('AI özeti oluştur')),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: InfoBanner(_err!, kind: BannerKind.warning)),
        if (d.ocrText != null && d.ocrText!.isNotEmpty)
          ExpansionTile(tilePadding: EdgeInsets.zero, title: const Text('Belge metni (OCR)'), children: [SelectableText(d.ocrText!, style: t.textTheme.bodySmall)]),
        if (_related.isNotEmpty) ...[
          const SectionTitle('Aynı kategorideki önceki belgelerle eşleştir'),
          for (final r in _related.take(5))
            ListTile(
              leading: const Icon(Icons.compare_arrows_rounded),
              title: Text(r.title),
              subtitle: Text(TrFormat.date(r.docDate ?? r.createdAt)),
              trailing: TextButton(onPressed: _busy ? null : () => _compareWith(r), child: const Text('Karşılaştır')),
            ),
        ],
        if (_compare != null) AiAnswerCard(text: _compare!, title: 'Belge karşılaştırması'),
        const DisclaimerText(text: 'Belgeler yalnızca bu cihazdaki uygulama klasöründe saklanır. AI özetleri bilgilendirme amaçlıdır.'),
      ]),
    );
  }
}
