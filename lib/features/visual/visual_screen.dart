import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/ai/ai_service.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';

/// Ultimate Visual Health Intelligence — sağlık fotoğrafları/videoları, zaman çizelgesi, karşılaştırma, AI açıklaması.
class VisualHealthScreen extends StatefulWidget {
  const VisualHealthScreen({super.key});
  @override
  State<VisualHealthScreen> createState() => _VisualHealthScreenState();
}

class _VisualHealthScreenState extends State<VisualHealthScreen> with SingleTickerProviderStateMixin {
  static const cats = [('derma', 'Cilt ve benler'), ('postop', 'Yara iyileşmesi'), ('genel', 'Diğer görünür değişimler')];
  late final _tabs = TabController(length: cats.length, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Görsel Sağlık Analizi',
      subtitle: 'Ultimate Visual Health Intelligence',
      icon: Icons.photo_camera_front_rounded,
      color: CategoryColors.ai,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final c in cats) Tab(text: c.$2)]),
      body: TabBarView(controller: _tabs, children: [
        for (final c in cats)
          ListView(padding: const EdgeInsets.all(16), children: [
            const InfoBanner('Fotoğrafları aynı ışıkta, aynı mesafeden ve mümkünse yanına ölçek (cetvel) koyarak çekin. AI açıklamaları teşhis veya kesin ölçüm değildir; değişiklik fark ederseniz hekiminize gösterin.'),
            const SizedBox(height: 12),
            PhotoTimeline(category: c.$1),
          ]),
      ]),
    );
  }
}

/// Seriler hâlinde fotoğraf zaman çizelgesi. Uzmanlık modüllerinde de kullanılır.
class PhotoTimeline extends StatefulWidget {
  const PhotoTimeline({super.key, required this.category});
  final String category;
  @override
  State<PhotoTimeline> createState() => _PhotoTimelineState();
}

class _PhotoTimelineState extends State<PhotoTimeline> {
  List<Map<String, Object?>> _all = [];
  String? _series;
  bool _busy = false;
  String? _err;

  bool _isVideo(String p) => RegExp(r'\.(mp4|mov|m4v|3gp|avi|mkv)$', caseSensitive: false).hasMatch(p);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await context.repo.photos(category: widget.category);
    if (!mounted) return;
    setState(() {
      _all = l;
      final series = l.map((e) => e['series'] as String).toSet();
      if (_series == null || !series.contains(_series)) _series = series.isEmpty ? null : series.first;
    });
  }

  List<Map<String, Object?>> get _items => _all.where((e) => e['series'] == _series).toList();

  Future<void> _add({bool camera = false, bool video = false}) async {
    var series = _series;
    if (series == null) {
      series = await _askSeries();
      if (series == null) return;
    }
    if (!mounted) return;
    final s = context.services;
    PickedFile? f;
    try {
      if (video) {
        final list = await s.files.pickMany(extensions: ['mp4', 'mov', 'm4v', '3gp']);
        f = list.isEmpty ? null : list.first;
      } else {
        f = camera ? await s.files.takePhoto() : await s.files.pickImage();
      }
    } on FileTooLarge catch (e) {
      toast(context, e.toString(), error: true);
      return;
    }
    if (f == null) return;
    String? quality;
    if (f.isImage) {
      final q = FileService.assessQuality(f.bytes);
      if (!q.ok) quality = q.issues.join(' ');
    }
    await s.repo.savePhoto({'series': series, 'category': widget.category, 'file_path': f.path, 'taken_at': DateTime.now().toIso8601String(), 'quality_note': quality});
    if (quality != null && mounted) toast(context, 'Kaydedildi. Kalite uyarısı: $quality');
    setState(() => _series = series);
    _load();
  }

  Future<String?> _askSeries() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni seri'),
        content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Seri adı (ör. Sol kol beni, Diz ameliyat yarası)')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Oluştur'))],
      ),
    );
    return ok == true && c.text.trim().isNotEmpty ? c.text.trim() : null;
  }

  Future<void> _analyze() async {
    final imgs = _items.where((e) => !_isVideo(e['file_path'] as String)).toList();
    if (imgs.isEmpty) {
      toast(context, 'Analiz için seride en az bir fotoğraf olmalı (video AI analizi desteklenmiyor).');
      return;
    }
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final s = context.services;
      final latest = imgs.last;
      final first = imgs.length > 1 ? imgs.first : null;
      final atts = <AiAttachment>[
        if (first != null) AiAttachment(mime: 'image/jpeg', bytes: FileService.downscaleForAi(await File(first['file_path'] as String).readAsBytes())),
        AiAttachment(mime: 'image/jpeg', bytes: FileService.downscaleForAi(await File(latest['file_path'] as String).readAsBytes())),
      ];
      final r = await s.healthAi.ask(
        first == null
            ? 'Bu sağlık fotoğrafında görünen özellikleri (renk, sınır, şekil, yüzey, çevre doku) tarafsızca tarif et. KESİN TEŞHİS KOYMA ve kesin ölçüm verme. '
                'Görüntü kalitesi değerlendirmeyi kısıtlıyorsa bunu belirt. Hangi durumlarda hekime başvurulmalı, kısaca yaz.'
            : 'İlk görüntü ${TrFormat.date(DateTime.parse(first['taken_at'] as String))}, ikinci görüntü ${TrFormat.date(DateTime.parse(latest['taken_at'] as String))} tarihli. '
                'İki görüntü arasındaki GÖRÜNÜR farkları (renk, boyut izlenimi, sınır, kızarıklık, iyileşme belirtileri) tarafsızca karşılaştır. Çekim açısı/ışık farklarının yanıltabileceğini belirt. '
                'Kesin teşhis veya kesin ölçüm verme; endişe verici değişimlerde hekime yönlendir.',
        module: 'Görsel sağlık analizi',
        attachments: atts,
        includeHistory: false,
      );
      await s.repo.savePhoto({...latest, 'ai_note': '${r.text}\n\n— ${r.provider}'});
      _load();
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final series = _all.map((e) => e['series'] as String).toSet().toList();
    final items = _items;
    final last = items.isEmpty ? null : items.last;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final s in series) ChoiceChip(label: Text(s), selected: s == _series, onSelected: (_) => setState(() => _series = s)),
        ActionChip(avatar: const Icon(Icons.add_rounded, size: 18), label: const Text('Yeni seri'), onPressed: () async {
          final s = await _askSeries();
          if (s != null) {
            setState(() => _series = s);
            _add();
          }
        }),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (Platform.isAndroid) FilledButton.icon(onPressed: () => _add(camera: true), icon: const Icon(Icons.photo_camera_rounded), label: const Text('Fotoğraf çek')),
        OutlinedButton.icon(onPressed: () => _add(), icon: const Icon(Icons.photo_library_rounded), label: const Text('Fotoğraf seç')),
        OutlinedButton.icon(onPressed: () => _add(video: true), icon: const Icon(Icons.videocam_rounded), label: const Text('Video ekle')),
        FilledButton.tonalIcon(onPressed: _busy || items.isEmpty ? null : _analyze, icon: const Icon(Icons.auto_awesome_rounded), label: Text(items.length > 1 ? 'İlk ve son görüntüyü karşılaştır' : 'AI açıklaması')),
      ]),
      if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: BusyOverlay(message: 'Görüntü değerlendiriliyor…')),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: InfoBanner(_err!, kind: BannerKind.warning)),
      const SizedBox(height: 12),
      if (items.isEmpty)
        Text(_series == null ? 'Henüz fotoğraf serisi yok.' : 'Bu seride görüntü yok.', style: t.textTheme.bodyMedium)
      else ...[
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (c, i) {
              final it = items[i];
              final path = it['file_path'] as String;
              final video = _isVideo(path);
              return InkWell(
                onTap: () => video ? context.services.files.open(path) : _view(i),
                onLongPress: () async {
                  if (!await confirm(context, title: 'Görüntü silinsin mi?', message: TrFormat.dateTime(DateTime.parse(it['taken_at'] as String)), ok: 'Sil', danger: true)) return;
                  await context.repo.deletePhoto(it['id'] as int);
                  await context.services.files.deleteStored(path);
                  _load();
                },
                child: Column(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 118,
                      height: 118,
                      child: video
                          ? Container(color: Colors.black87, child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 44))
                          : Image.file(File(path), fit: BoxFit.cover, cacheWidth: 300, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(TrFormat.date(DateTime.parse(it['taken_at'] as String)), style: t.textTheme.bodySmall),
                ]),
              );
            },
          ),
        ),
        if (last?['quality_note'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: InfoBanner('Son görüntü kalitesi: ${last!['quality_note']}', kind: BannerKind.warning)),
        if (last?['ai_note'] != null) Padding(padding: const EdgeInsets.only(top: 10), child: AiAnswerCard(text: last!['ai_note'] as String, title: 'Görsel değerlendirme')),
        const SizedBox(height: 6),
        Text('Dokunun: büyüt/karşılaştır • Basılı tutun: sil • Video yapay zekâ analizi desteklenmez; videolar arşivlenir ve sistem oynatıcısında açılır.', style: t.textTheme.bodySmall),
      ],
    ]);
  }

  void _view(int index) {
    final imgs = _items.where((e) => !_isVideo(e['file_path'] as String)).toList();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => _CompareView(items: imgs, initial: imgs.indexWhere((e) => e['id'] == _items[index]['id']))));
  }
}

class _CompareView extends StatefulWidget {
  const _CompareView({required this.items, required this.initial});
  final List<Map<String, Object?>> items;
  final int initial;
  @override
  State<_CompareView> createState() => _CompareViewState();
}

class _CompareViewState extends State<_CompareView> {
  late int _a = 0, _b = widget.initial < 0 ? widget.items.length - 1 : widget.initial;
  double _split = 0.5;
  bool _compare = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.items[_a], b = widget.items[_b];
    Widget img(Map<String, Object?> m) => Image.file(File(m['file_path'] as String), fit: BoxFit.contain);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_compare ? 'Karşılaştırma' : TrFormat.dateTime(DateTime.parse(b['taken_at'] as String))),
        actions: [
          if (widget.items.length > 1)
            TextButton.icon(
              onPressed: () => setState(() => _compare = !_compare),
              icon: const Icon(Icons.compare_rounded, color: Colors.white),
              label: Text(_compare ? 'Tek görüntü' : 'Karşılaştır', style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: _compare
              ? LayoutBuilder(
                  builder: (c, cons) => GestureDetector(
                    onHorizontalDragUpdate: (d) => setState(() => _split = (d.localPosition.dx / cons.maxWidth).clamp(0.02, 0.98)),
                    child: Stack(fit: StackFit.expand, children: [
                      img(b),
                      ClipRect(clipper: _LeftClip(_split), child: img(a)),
                      Positioned(left: cons.maxWidth * _split - 1, top: 0, bottom: 0, child: Container(width: 2, color: AppColors.turquoise)),
                      Positioned(left: 8, top: 8, child: _label(TrFormat.date(DateTime.parse(a['taken_at'] as String)))),
                      Positioned(right: 8, top: 8, child: _label(TrFormat.date(DateTime.parse(b['taken_at'] as String)))),
                    ]),
                  ),
                )
              : InteractiveViewer(maxScale: 6, child: Center(child: img(b))),
        ),
        if (widget.items.length > 1)
          SizedBox(
            height: 70,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(8), children: [
              for (var i = 0; i < widget.items.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _compare ? (_a = i) : (_b = i)),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(border: Border.all(color: (i == _b || (_compare && i == _a)) ? AppColors.turquoise : Colors.transparent, width: 2)),
                    child: Image.file(File(widget.items[i]['file_path'] as String), width: 54, height: 54, fit: BoxFit.cover, cacheWidth: 120),
                  ),
                ),
            ]),
          ),
        if (_compare) const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Kaydırıcıyı sürükleyin • alttan sol görüntüyü seçin', style: TextStyle(color: Colors.white70))),
      ]),
    );
  }

  Widget _label(String s) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), color: Colors.black54, child: Text(s, style: const TextStyle(color: Colors.white)));
}

class _LeftClip extends CustomClipper<Rect> {
  _LeftClip(this.f);
  final double f;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * f, size.height);
  @override
  bool shouldReclip(covariant _LeftClip old) => old.f != f;
}
