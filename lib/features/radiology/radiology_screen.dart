import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart' show FileType;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/ai/ai_service.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';
import 'dicom.dart';

/// Radyoloji ve görüntüleme merkezi: çalışma arşivi, DICOM görüntüleyici, rapor açıklama, karşılaştırma.
class RadiologyScreen extends StatefulWidget {
  const RadiologyScreen({super.key});
  @override
  State<RadiologyScreen> createState() => _RadiologyScreenState();
}

class ImagingStudy {
  ImagingStudy(this.row);
  final Map<String, Object?> row;
  int get id => row['id'] as int;
  String get modality => row['modality'] as String? ?? '';
  String get bodyPart => row['body_part'] as String? ?? '';
  String get title => (row['title'] as String?)?.trim().isNotEmpty == true ? row['title'] as String : '$modality ${bodyPart.isEmpty ? '' : '— $bodyPart'}';
  DateTime? get date => row['study_date'] == null ? null : DateTime.tryParse(row['study_date'] as String);
  String? get report => row['report_text'] as String?;
  String? get aiExplanation => row['ai_explanation'] as String?;
  List<String> get files => row['files'] == null ? [] : List<String>.from(jsonDecode(row['files'] as String) as List);
}

const modalities = ['Röntgen', 'BT', 'MR', 'Ultrason', 'Mamografi', 'PET-BT', 'Kemik yoğunluğu (DEXA)', 'EKO', 'Diğer'];

class _RadiologyScreenState extends State<RadiologyScreen> {
  List<ImagingStudy> _studies = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await context.repo.imagingStudies();
    if (mounted) setState(() => _studies = r.map(ImagingStudy.new).toList());
  }

  Future<void> _open(ImagingStudy? s) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudyDetail(study: s)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Radyoloji ve Görüntüleme',
      subtitle: 'DICOM görüntüleyici • rapor açıklama • karşılaştırma',
      icon: Icons.medical_information_rounded,
      color: CategoryColors.imaging,
      fab: FloatingActionButton.extended(onPressed: () => _open(null), icon: const Icon(Icons.add_rounded), label: const Text('Çalışma ekle')),
      actions: [
        if (_studies.length >= 2)
          IconButton(
            tooltip: 'İki çalışmayı karşılaştır',
            icon: const Icon(Icons.compare_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompareStudies(studies: _studies))),
          ),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const InfoBanner(
          kind: BannerKind.warning,
          'Görüntüleri yalnızca uzman radyolog yorumlayabilir. Furkan AI görüntüye bakarak tanı koymaz; raporunuzdaki terimleri sadeleştirir ve doktorunuza sorabileceğiniz soruları hazırlar.',
        ),
        const SizedBox(height: 12),
        if (_studies.isEmpty)
          const EmptyState(
            icon: Icons.image_search_rounded,
            title: 'Henüz görüntüleme çalışması yok',
            message: 'MR, BT, röntgen veya ultrason raporlarınızı ve DICOM (.dcm) / JPG görüntülerinizi ekleyin. Sıkıştırmasız DICOM ve JPEG Baseline desteklenir.',
          ),
        for (final s in _studies)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              onTap: () => _open(s),
              child: Row(children: [
                CircleAvatar(backgroundColor: CategoryColors.imaging.withValues(alpha: 0.15), child: Text(s.modality.characters.take(2).toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      [if (s.date != null) TrFormat.date(s.date!), '${s.files.length} dosya', if (s.report?.isNotEmpty == true) 'rapor var', if (s.aiExplanation != null) 'AI açıklaması var'].join(' • '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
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

/// Dosyayı yükleyip DICOM ise çözümler (arka planda).
Future<DicomImage> loadDicom(String path) async {
  final bytes = await File(path).readAsBytes();
  return compute(DicomParser.parse, bytes);
}

bool isDicomPath(String p) {
  final l = p.toLowerCase();
  return l.endsWith('.dcm') || l.endsWith('.dicom') || !l.contains('.') || RegExp(r'\.\d+$').hasMatch(l);
}

class StudyDetail extends StatefulWidget {
  const StudyDetail({super.key, this.study});
  final ImagingStudy? study;
  @override
  State<StudyDetail> createState() => _StudyDetailState();
}

class _StudyDetailState extends State<StudyDetail> {
  late String _modality = widget.study?.modality ?? 'MR';
  late final _bodyPart = TextEditingController(text: widget.study?.bodyPart ?? '');
  late final _title = TextEditingController(text: widget.study?.row['title'] as String? ?? '');
  late final _report = TextEditingController(text: widget.study?.report ?? '');
  late DateTime _date = widget.study?.date ?? DateTime.now();
  late List<String> _files = widget.study?.files ?? [];
  late String? _ai = widget.study?.aiExplanation;
  String? _aiProvider, _err;
  bool _busy = false;
  late int? _id = widget.study?.id;

  Future<void> _save({bool pop = true}) async {
    _id = await context.repo.saveImaging({
      'id': _id,
      'modality': _modality,
      'body_part': _bodyPart.text.trim(),
      'title': _title.text.trim(),
      'study_date': TrFormat.isoDate(_date),
      'report_text': _report.text.trim(),
      'ai_explanation': _ai,
      'files': jsonEncode(_files),
    });
    if (pop && mounted) Navigator.pop(context);
  }

  Future<void> _addFiles() async {
    try {
      final picked = await context.services.files.pickMany(type: FileType.any);
      if (picked.isEmpty) return;
      setState(() => _files = [..._files, ...picked.map((e) => e.path)]);
    } on FileTooLarge catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  Future<void> _readReportFromFile() async {
    final s = context.services;
    final f = await s.files.pickDocument();
    if (f == null || !mounted) return;
    if (!await ensureAiConsent(context)) return;
    setState(() => _busy = true);
    try {
      final j = await s.healthAi.askJson(
        'Bu bir radyoloji raporudur. Rapor metnini aynen çıkar (okunamayan yerleri [okunamadı] yaz, tahmin etme). '
        'Biçim: {"modality":"Röntgen|BT|MR|Ultrason|Mamografi|PET-BT|Kemik yoğunluğu (DEXA)|EKO|Diğer","body_part":"","date":"GG.AA.YYYY veya null","report_text":""}',
        attachments: [AiAttachment(mime: f.isImage ? 'image/jpeg' : f.mime, bytes: f.isImage ? FileService.downscaleForAi(f.bytes, maxSide: 2200) : f.bytes)],
        includeHistory: false,
        task: 'document',
      );
      setState(() {
        if (modalities.contains(j['modality'])) _modality = j['modality'] as String;
        if ((j['body_part'] as String?)?.isNotEmpty == true) _bodyPart.text = j['body_part'] as String;
        final d = TrFormat.parseDate((j['date'] as String?) ?? '');
        if (d != null) _date = d;
        if ((j['report_text'] as String?)?.isNotEmpty == true) _report.text = j['report_text'] as String;
        _files = [..._files, f.path];
      });
      if (mounted) toast(context, 'Rapor metni çıkarıldı. Lütfen orijinal raporla karşılaştırarak kontrol edin.');
    } on AiException catch (e) {
      if (mounted) toast(context, e.userMessage, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _explain() async {
    if (_report.text.trim().length < 20) {
      toast(context, 'Açıklama için önce rapor metnini girin veya rapordan okuyun.', error: true);
      return;
    }
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await context.services.healthAi.ask(
        'Aşağıdaki $_modality raporunu (${_bodyPart.text}) hasta için sade Türkçe ile açıkla:\n'
        '1) Raporun genel özeti, 2) Geçen tıbbi terimlerin anlamı (tablo gibi madde madde), 3) Hangi bulgular genellikle önemsiz/yaşa bağlı, hangileri doktorla mutlaka konuşulmalı, '
        '4) Doktora sorulacak 5 soru. Kesin tanı koyma; "radyolog/hekiminiz değerlendirmeli" ifadesini kullan.\n\nRAPOR:\n${_report.text.trim()}',
        module: 'Radyoloji',
        includeHistory: false,
      );
      setState(() {
        _ai = r.text;
        _aiProvider = r.provider;
      });
      await _save(pop: false);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: widget.study == null ? 'Yeni görüntüleme çalışması' : 'Çalışma detayı',
      icon: Icons.medical_information_rounded,
      color: CategoryColors.imaging,
      actions: [
        if (_id != null)
          IconButton(
            tooltip: 'Sil',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              if (!await confirm(context, title: 'Çalışma silinsin mi?', message: 'Çalışma kaydı ve eklenen dosyalar bu cihazdan silinir.', danger: true, ok: 'Sil')) return;
              if (!context.mounted) return;
              for (final f in _files) {
                await context.services.files.deleteStored(f);
              }
              if (!context.mounted) return;
              await context.repo.deleteImaging(_id!);
              if (context.mounted) Navigator.pop(context);
            },
          ),
        TextButton(onPressed: _save, child: const Text('Kaydet')),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DropdownButtonFormField<String>(
              initialValue: _modality,
              decoration: const InputDecoration(labelText: 'Tetkik türü'),
              items: [for (final m in modalities) DropdownMenuItem(value: m, child: Text(m))],
              onChanged: (v) => setState(() => _modality = v ?? _modality),
            ),
            const SizedBox(height: 10),
            TextField(controller: _bodyPart, decoration: const InputDecoration(labelText: 'Bölge (ör. Lomber omurga, Beyin, Diz)')),
            const SizedBox(height: 10),
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Başlık (isteğe bağlı)')),
            const SizedBox(height: 10),
            DateTimeField(label: 'Tetkik tarihi', value: _date, dateOnly: true, onChanged: (d) => setState(() => _date = d)),
          ]),
        ),
        const SectionTitle('Görüntüler ve dosyalar'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(onPressed: _addFiles, icon: const Icon(Icons.add_photo_alternate_rounded), label: const Text('DICOM / görüntü ekle')),
          if (_files.any(isDicomPath) || _files.any(_isImage))
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DicomViewerScreen(files: _files.where((f) => isDicomPath(f) || _isImage(f)).toList(), title: _title.text.isEmpty ? _modality : _title.text))),
              icon: const Icon(Icons.visibility_rounded),
              label: const Text('Görüntüleyicide aç'),
            ),
        ]),
        const SizedBox(height: 8),
        for (final f in _files)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(isDicomPath(f) ? Icons.grid_on_rounded : _isImage(f) ? Icons.image_rounded : Icons.picture_as_pdf_rounded),
            title: Text(f.split(Platform.pathSeparator).last, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.open_in_new_rounded), tooltip: 'Aç', onPressed: () => context.services.files.open(f)),
              IconButton(icon: const Icon(Icons.close_rounded), tooltip: 'Listeden çıkar', onPressed: () => setState(() => _files = [..._files]..remove(f))),
            ]),
          ),
        const SectionTitle('Radyoloji raporu'),
        TextField(controller: _report, minLines: 5, maxLines: 16, decoration: const InputDecoration(hintText: 'Rapor metnini yapıştırın veya rapor fotoğrafı/PDF\'inden okutun', alignLabelWithHint: true)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _busy ? null : _readReportFromFile, icon: const Icon(Icons.document_scanner_rounded), label: const Text('Rapordan oku (OCR)')),
          FilledButton.icon(onPressed: _busy ? null : _explain, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('Raporu sade dille açıkla')),
        ]),
        const SizedBox(height: 12),
        if (_busy) const BusyOverlay(message: 'Furkan AI çalışıyor…'),
        if (_err != null) InfoBanner(_err!, kind: BannerKind.danger),
        if (_ai != null) AiAnswerCard(text: _ai!, provider: _aiProvider, title: 'Rapor açıklaması'),
        const SizedBox(height: 8),
        const DisclaimerText(text: 'Rapor açıklaması bilgilendirme amaçlıdır. Görüntülerin klinik yorumu yalnızca radyolog ve hekiminiz tarafından yapılabilir.'),
      ]),
    );
  }
}

bool _isImage(String p) => RegExp(r'\.(png|jpe?g|webp|bmp)$', caseSensitive: false).hasMatch(p);

/// Seri halinde DICOM/görüntü görüntüleyici: kesit kaydırma, pencere/seviye, yakınlaştırma, ters çevirme.
class DicomViewerScreen extends StatefulWidget {
  const DicomViewerScreen({super.key, required this.files, required this.title});
  final List<String> files;
  final String title;
  @override
  State<DicomViewerScreen> createState() => _DicomViewerScreenState();
}

class _Slice {
  _Slice(this.path, {this.dicom, this.frame = 0, this.error});
  final String path;
  final DicomImage? dicom;
  final int frame;
  final String? error;
}

class _DicomViewerScreenState extends State<DicomViewerScreen> {
  List<_Slice> _slices = [];
  int _idx = 0;
  double _wc = 128, _ww = 256;
  bool _invert = false, _loading = true, _showInfo = true;
  ui.Image? _img;
  int _renderToken = 0;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final out = <_Slice>[];
    for (final f in widget.files) {
      if (_isImage(f)) {
        out.add(_Slice(f));
        continue;
      }
      try {
        final d = await loadDicom(f);
        for (var k = 0; k < d.frameCount; k++) {
          out.add(_Slice(f, dicom: d, frame: k));
        }
      } on DicomException catch (e) {
        out.add(_Slice(f, error: e.message));
      } catch (e) {
        out.add(_Slice(f, error: 'Dosya okunamadı: DICOM biçiminde değil veya bozuk.'));
      }
    }
    out.sort((a, b) {
      final ia = a.dicom?.instanceNumber ?? 0, ib = b.dicom?.instanceNumber ?? 0;
      if (ia != ib) return ia.compareTo(ib);
      return a.frame.compareTo(b.frame);
    });
    if (!mounted) return;
    setState(() {
      _slices = out;
      _loading = false;
    });
    _resetWindow();
  }

  void _resetWindow() {
    final d = _cur?.dicom;
    if (d == null) {
      _render();
      return;
    }
    if (d.windowCenter != null && d.windowWidth != null) {
      _wc = d.windowCenter!;
      _ww = d.windowWidth!;
    } else {
      final (lo, hi) = d.valueRange;
      _wc = (lo + hi) / 2;
      _ww = (hi - lo).abs().clamp(1, 1e6).toDouble();
    }
    _render();
  }

  _Slice? get _cur => _slices.isEmpty ? null : _slices[_idx.clamp(0, _slices.length - 1)];

  Future<void> _render() async {
    final s = _cur;
    final d = s?.dicom;
    if (d == null) {
      setState(() => _img = null);
      return;
    }
    final token = ++_renderToken;
    var rgba = d.toRgba(s!.frame, _wc, _ww);
    if (_invert) {
      rgba = Uint8List.fromList(rgba);
      for (var i = 0; i < rgba.length; i += 4) {
        rgba[i] = 255 - rgba[i];
        rgba[i + 1] = 255 - rgba[i + 1];
        rgba[i + 2] = 255 - rgba[i + 2];
      }
    }
    ui.decodeImageFromPixels(rgba, d.width, d.height, ui.PixelFormat.rgba8888, (img) {
      if (!mounted || token != _renderToken) return;
      setState(() => _img = img);
    });
  }

  void _go(int delta) {
    if (_slices.isEmpty) return;
    setState(() => _idx = (_idx + delta).clamp(0, _slices.length - 1));
    _render();
  }

  @override
  Widget build(BuildContext context) {
    final s = _cur;
    final d = s?.dicom;
    final isCt = d?.modality == 'CT';
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
        actions: [
          IconButton(tooltip: 'Bilgi katmanı', icon: Icon(_showInfo ? Icons.info_rounded : Icons.info_outline_rounded), onPressed: () => setState(() => _showInfo = !_showInfo)),
          IconButton(
            tooltip: 'Renkleri ters çevir',
            icon: const Icon(Icons.invert_colors_rounded),
            onPressed: () {
              setState(() => _invert = !_invert);
              _render();
            },
          ),
          IconButton(tooltip: 'Pencereyi sıfırla', icon: const Icon(Icons.restart_alt_rounded), onPressed: _resetWindow),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _slices.isEmpty
              ? const Center(child: Text('Görüntü yok', style: TextStyle(color: Colors.white70)))
              : Column(children: [
                  Expanded(
                    child: Listener(
                      onPointerSignal: (e) {
                        if (e is PointerScrollEvent) _go(e.scrollDelta.dy > 0 ? 1 : -1);
                      },
                      child: GestureDetector(
                        // Sağ tık sürükleme veya iki parmakla değil — tek parmak dikey/yatay sürükleme ile pencere/seviye
                        onSecondaryTapDown: (_) {},
                        child: Stack(children: [
                          Positioned.fill(
                            child: InteractiveViewer(
                              maxScale: 8,
                              child: Center(
                                child: s!.error != null
                                    ? Padding(padding: const EdgeInsets.all(24), child: Text(s.error!, style: const TextStyle(color: Colors.orangeAccent), textAlign: TextAlign.center))
                                    : d == null
                                        ? Image.file(File(s.path), fit: BoxFit.contain, color: _invert ? Colors.white : null, colorBlendMode: _invert ? BlendMode.difference : null)
                                        : _img == null
                                            ? const CircularProgressIndicator()
                                            : AspectRatio(aspectRatio: d.width / d.height, child: RawImage(image: _img, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                              ),
                            ),
                          ),
                          if (_showInfo && d != null)
                            Positioned(
                              left: 10,
                              top: 8,
                              child: DefaultTextStyle(
                                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('${d.modality} ${d.meta['BodyPartExamined'] ?? ''}'),
                                  if (d.meta['SeriesDescription']?.isNotEmpty == true) Text(d.meta['SeriesDescription']!),
                                  Text('${d.width}×${d.height}  •  ${d.transferSyntax}'),
                                  if (d.meta['SliceThickness']?.isNotEmpty == true) Text('Kesit kalınlığı: ${d.meta['SliceThickness']} mm'),
                                  if (d.sliceLocation != null) Text('Konum: ${TrFormat.num(d.sliceLocation!)} mm'),
                                ]),
                              ),
                            ),
                          if (_showInfo)
                            Positioned(
                              right: 10,
                              top: 8,
                              child: Text('Kesit ${_idx + 1} / ${_slices.length}${d == null || d.isColor ? '' : '\nP: ${_wc.round()}  G: ${_ww.round()}'}', textAlign: TextAlign.right, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ),
                        ]),
                      ),
                    ),
                  ),
                  Container(
                    color: const Color(0xFF111111),
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                    child: SafeArea(
                      top: false,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        if (_slices.length > 1)
                          Row(children: [
                            IconButton(color: Colors.white, onPressed: () => _go(-1), icon: const Icon(Icons.chevron_left_rounded)),
                            Expanded(
                              child: Slider(
                                value: _idx.toDouble(),
                                min: 0,
                                max: (_slices.length - 1).toDouble(),
                                divisions: _slices.length - 1,
                                label: 'Kesit ${_idx + 1}',
                                onChanged: (v) {
                                  setState(() => _idx = v.round());
                                  _render();
                                },
                              ),
                            ),
                            IconButton(color: Colors.white, onPressed: () => _go(1), icon: const Icon(Icons.chevron_right_rounded)),
                          ]),
                        if (d != null && !d.isColor) ...[
                          _wlSlider('Pencere merkezi (seviye)', _wc, -1200, 3000, (v) => _wc = v),
                          _wlSlider('Pencere genişliği', _ww, 1, 4000, (v) => _ww = v),
                          if (isCt)
                            Wrap(spacing: 6, children: [
                              for (final e in ctPresets.entries)
                                ActionChip(
                                  label: Text(e.key),
                                  onPressed: () {
                                    _wc = e.value.$1;
                                    _ww = e.value.$2;
                                    _render();
                                  },
                                ),
                            ]),
                        ],
                      ]),
                    ),
                  ),
                ]),
    );
  }

  Widget _wlSlider(String label, double v, double min, double max, void Function(double) set) {
    final (lo, hi) = _cur?.dicom?.valueRange ?? (min, max);
    final mn = label.contains('genişliği') ? 1.0 : (lo < min ? lo : min);
    final mx = label.contains('genişliği') ? ((hi - lo).abs() * 2).clamp(max, 70000).toDouble() : (hi > max ? hi : max);
    return Row(children: [
      SizedBox(width: 150, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))),
      Expanded(
        child: Slider(
          value: v.clamp(mn, mx),
          min: mn,
          max: mx,
          onChanged: (x) {
            setState(() => set(x));
            _render();
          },
        ),
      ),
    ]);
  }
}

/// İki çalışmayı yan yana (geniş ekranda) veya alt alta karşılaştırır.
class CompareStudies extends StatefulWidget {
  const CompareStudies({super.key, required this.studies});
  final List<ImagingStudy> studies;
  @override
  State<CompareStudies> createState() => _CompareStudiesState();
}

class _CompareStudiesState extends State<CompareStudies> {
  late ImagingStudy _a = widget.studies.length > 1 ? widget.studies[1] : widget.studies.first;
  late ImagingStudy _b = widget.studies.first;
  String? _ai, _err;
  bool _busy = false;

  Future<void> _compare() async {
    if ((_a.report ?? '').isEmpty || (_b.report ?? '').isEmpty) {
      setState(() => _err = 'Karşılaştırma için iki çalışmada da rapor metni olmalı.');
      return;
    }
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await context.services.healthAi.ask(
        'İki radyoloji raporunu karşılaştır. Önceki (${_a.date == null ? '' : TrFormat.date(_a.date!)}): ${_a.report}\n\nSonraki (${_b.date == null ? '' : TrFormat.date(_b.date!)}): ${_b.report}\n\n'
        'Raporlarda açıkça yazan değişiklikleri (boyut, yeni/kaybolan bulgu, "stabil" ifadeleri) madde madde sade Türkçe ile listele. Raporda olmayan bir yorumu ekleme. Sonunda doktora sorulacak 3 soru ver.',
        module: 'Radyoloji karşılaştırma',
        includeHistory: false,
      );
      setState(() => _ai = r.text);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _side(ImagingStudy s, void Function(ImagingStudy) pick) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DropdownButton<int>(
            isExpanded: true,
            value: s.id,
            items: [for (final x in widget.studies) DropdownMenuItem(value: x.id, child: Text('${x.title} ${x.date == null ? '' : '(${TrFormat.date(x.date!)})'}', overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => pick(widget.studies.firstWhere((e) => e.id == v))),
          ),
          const SizedBox(height: 8),
          if (s.files.any((f) => isDicomPath(f) || _isImage(f)))
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DicomViewerScreen(files: s.files.where((f) => isDicomPath(f) || _isImage(f)).toList(), title: s.title))),
              icon: const Icon(Icons.visibility_rounded),
              label: const Text('Görüntüleri aç'),
            ),
          const SizedBox(height: 8),
          Text(s.report?.isNotEmpty == true ? s.report! : 'Rapor metni yok', maxLines: 14, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final a = _side(_a, (x) => _a = x), b = _side(_b, (x) => _b = x);
    return ModuleScaffold(
      title: 'Çalışma karşılaştırma',
      icon: Icons.compare_rounded,
      color: CategoryColors.imaging,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (wide) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]) else ...[a, const SizedBox(height: 12), b],
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _busy ? null : _compare, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('Raporlardaki değişiklikleri açıkla')),
        const SizedBox(height: 12),
        if (_busy) const BusyOverlay(message: 'Raporlar karşılaştırılıyor…'),
        if (_err != null) InfoBanner(_err!, kind: BannerKind.danger),
        if (_ai != null) AiAnswerCard(text: _ai!, title: 'Rapor karşılaştırması'),
      ]),
    );
  }
}
