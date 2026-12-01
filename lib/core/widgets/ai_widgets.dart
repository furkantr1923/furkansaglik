import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ai/ai_service.dart';
import '../ai/health_ai.dart';
import '../services/services.dart';
import '../services/speech_services.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

/// AI kullanımından önce açık onay alınır: hangi verinin hangi servise gittiği anlatılır.
Future<bool> ensureAiConsent(BuildContext context) async {
  final st = context.read<AppState>();
  if (st.aiConsent) return true;
  var share = st.aiShareHistory;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        icon: const Icon(Icons.privacy_tip_rounded, color: AppColors.turquoise, size: 36),
        title: const Text('Yapay zekâ veri aktarımı onayı'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text(
              'AI özellikleri, sorunuzu ve gerekli en az sağlık bilgisini internet üzerinden yapay zekâ servislerine gönderir:',
            ),
            const SizedBox(height: 10),
            const Text('• Furkan AI sunucusu (Cloudflare) → Google Gemini veya Groq\n• Yedek: Pollinations (anonim, yalnızca metin)'),
            const SizedBox(height: 10),
            const Text('Ad, soyad ve doğum tarihiniz ASLA gönderilmez. Yaş yalnızca 5 yıllık aralık olarak paylaşılır. '
                'Yüklediğiniz fotoğraf/PDF yalnızca siz analiz istediğinizde gönderilir.'),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: share,
              onChanged: (v) => setS(() => share = v),
              title: const Text('Sağlık geçmişimi yanıtlarda dikkate al'),
              subtitle: const Text('Kronik hastalık, alerji ve ilaç adları paylaşılır. İstediğiniz zaman Ayarlar\'dan kapatabilirsiniz.'),
            ),
            const SizedBox(height: 4),
            const Text('AI bir doktor değildir; yanıtlar bilgilendirme amaçlıdır.', style: TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Kabul etmiyorum')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Anladım, onaylıyorum')),
        ],
      ),
    ),
  );
  if (ok == true) {
    await st.setAiShareHistory(share);
    await st.setAiConsent(true);
    return true;
  }
  return false;
}

/// AI yanıt kartı: sağlayıcı bilgisi, sesli okuma, kopyalama ve kaynak doğrulama.
class AiAnswerCard extends StatefulWidget {
  const AiAnswerCard({super.key, required this.text, this.provider, this.title = 'Furkan AI değerlendirmesi'});
  final String text;
  final String? provider;
  final String title;

  @override
  State<AiAnswerCard> createState() => _AiAnswerCardState();
}

class _AiAnswerCardState extends State<AiAnswerCard> {
  List<SourceCheck>? _checks;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    if (SourceVerifier.extractUrls(widget.text).isNotEmpty) _verify();
  }

  Future<void> _verify() async {
    setState(() => _checking = true);
    final r = await context.services.sources.verify(widget.text);
    if (mounted) {
      setState(() {
      _checks = r;
      _checking = false;
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final tts = context.watch<TtsService>();
    return AppCard(
      borderColor: AppColors.purple.withValues(alpha: 0.35),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.purple, AppColors.turquoise]), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
          IconButton(
            tooltip: tts.speaking ? 'Durdur' : 'Sesli dinle',
            icon: Icon(tts.speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded),
            onPressed: () => tts.speaking ? tts.stop() : tts.speak(widget.text),
          ),
          IconButton(
            tooltip: 'Kopyala',
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: widget.text));
              toast(context, 'Yanıt kopyalandı');
            },
          ),
        ]),
        const SizedBox(height: 8),
        RichMarkdown(widget.text),
        if (_checking) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        if (_checks != null && _checks!.isNotEmpty) ...[
          const Divider(height: 24),
          Text('Kaynak doğrulama', style: t.textTheme.labelLarge),
          const SizedBox(height: 4),
          for (final c in _checks!)
            InkWell(
              onTap: () => launchUrl(c.url, mode: LaunchMode.externalApplication),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(c.trusted && c.reachable ? Icons.verified_rounded : Icons.report_gmailerrorred_rounded,
                      size: 18, color: c.trusted && c.reachable ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${c.url.host}${c.url.path.length > 1 ? c.url.path : ''} — ${c.trusted ? 'güvenilir kurum' : 'güvenilirliği doğrulanmadı'}, ${c.reachable ? 'erişilebilir' : 'erişilemedi'}',
                      style: t.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Text(
          '${widget.provider != null ? 'Kaynak servis: ${widget.provider} • ' : ''}${HealthAi.disclaimer}',
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
      ]),
    );
  }
}

/// Kriz durumunda gösterilen destek kartı.
class CrisisCard extends StatelessWidget {
  const CrisisCard({super.key});
  @override
  Widget build(BuildContext context) {
    return InfoBanner(
      'Şu an kendinizi güvende hissetmiyorsanız lütfen hemen 112 Acil Çağrı Merkezi\'ni arayın veya en yakın acil servise gidin. '
      'Güvendiğiniz bir yakınınıza ulaşın. Bir psikiyatri uzmanı ya da psikolog ile görüşmek de yardımcı olabilir. Yalnız değilsiniz.',
      kind: BannerKind.danger,
      title: 'Destek almak önemli',
      icon: Icons.favorite_rounded,
      action: '112\'yi ara',
      onAction: () => launchUrl(Uri.parse('tel:112')),
    );
  }
}

class EmergencyCard extends StatelessWidget {
  const EmergencyCard({super.key});
  @override
  Widget build(BuildContext context) {
    return InfoBanner(
      'Anlattığınız belirtiler acil değerlendirme gerektirebilir. Beklemeyin: 112\'yi arayın veya en yakın acil servise başvurun.',
      kind: BannerKind.danger,
      title: 'Olası acil durum',
      action: '112\'yi ara',
      onAction: () => launchUrl(Uri.parse('tel:112')),
    );
  }
}

/// Modül içinden hızlı AI sorusu için alt sayfa.
Future<void> showAskAi(BuildContext context, {required String module, String? initial, List<String> extra = const [], String hint = 'Sorunuzu yazın…'}) async {
  if (!await ensureAiConsent(context)) return;
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: _AskAiSheet(module: module, initial: initial, extra: extra, hint: hint),
    ),
  );
}

class _AskAiSheet extends StatefulWidget {
  const _AskAiSheet({required this.module, this.initial, this.extra = const [], required this.hint});
  final String module;
  final String? initial;
  final List<String> extra;
  final String hint;
  @override
  State<_AskAiSheet> createState() => _AskAiSheetState();
}

class _AskAiSheetState extends State<_AskAiSheet> {
  late final _c = TextEditingController(text: widget.initial);
  bool _busy = false;
  AiResponse? _res;
  String? _err;
  bool _crisis = false, _emergency = false;

  Future<void> _ask() async {
    final q = _c.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _err = null;
      _res = null;
      _crisis = HealthAi.detectCrisis(q);
      _emergency = HealthAi.detectEmergency(q);
    });
    try {
      final s = context.services;
      final r = await s.healthAi.ask(q, module: widget.module, includeHistory: s.state.aiShareHistory, extra: widget.extra);
      setState(() => _res = r);
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (c, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Text('Furkan AI — ${widget.module}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(controller: _c, minLines: 2, maxLines: 6, decoration: InputDecoration(hintText: widget.hint)),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _busy ? null : _ask, icon: const Icon(Icons.auto_awesome_rounded), label: Text(_busy ? 'Yanıt hazırlanıyor…' : 'Sor')),
        const SizedBox(height: 12),
        if (_crisis) const CrisisCard(),
        if (_emergency) const EmergencyCard(),
        if (_busy) const BusyOverlay(message: 'Yapay zekâ yanıtı hazırlanıyor…'),
        if (_err != null) InfoBanner(_err!, kind: BannerKind.warning, title: 'AI şu anda kullanılamıyor'),
        if (_res != null) AiAnswerCard(text: _res!.text, provider: _res!.provider),
      ]),
    );
  }
}
