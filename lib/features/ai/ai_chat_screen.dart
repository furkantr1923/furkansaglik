import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/ai/health_ai.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/file_service.dart';
import '../../core/services/services.dart';
import '../../core/services/speech_services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';

/// Furkan AI Health Assistant — metin/sesli sohbet, fotoğraf ve PDF analizi, geçmiş sohbetler, sağlık hafızası.
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, this.embedded = false, this.initialQuestion});
  final bool embedded;
  final String? initialQuestion;
  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  List<AiConversation> _convs = [];
  int? _convId;
  List<AiMessage> _msgs = [];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<PickedFile> _attach = [];
  bool _busy = false;
  String? _error;
  bool _crisis = false, _emergency = false;

  @override
  void initState() {
    super.initState();
    _loadConvs();
    if (widget.initialQuestion != null) {
      _input.text = widget.initialQuestion!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _send());
    }
  }

  Future<void> _loadConvs() async {
    final c = await context.repo.conversations();
    if (mounted) setState(() => _convs = c);
  }

  Future<void> _open(int? id) async {
    final msgs = id == null ? <AiMessage>[] : await context.repo.messages(id);
    setState(() {
      _convId = id;
      _msgs = msgs;
      _error = null;
      _crisis = false;
      _emergency = false;
    });
    _toBottom();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      });

  Future<void> _send() async {
    final q = _input.text.trim();
    if (q.isEmpty && _attach.isEmpty) return;
    if (!await ensureAiConsent(context)) return;
    final s = context.services;
    final repo = s.repo;
    final question = q.isEmpty ? 'Ekteki belgeyi/görseli sağlık açısından anlaşılır şekilde açıkla.' : q;
    setState(() {
      _busy = true;
      _error = null;
      _crisis = HealthAi.detectCrisis(question);
      _emergency = HealthAi.detectEmergency(question);
    });
    _convId ??= await repo.createConversation(question.length > 48 ? '${question.substring(0, 48)}…' : question);
    final userMsg = AiMessage(convId: _convId, role: 'user', content: question, attachments: [for (final a in _attach) a.path]);
    await repo.addMessage(userMsg);
    final atts = [
      for (final a in _attach) AiAttachment(mime: a.isImage ? 'image/jpeg' : a.mime, bytes: a.isImage ? FileService.downscaleForAi(a.bytes) : a.bytes, name: a.name),
    ];
    setState(() {
      _msgs.add(userMsg);
      _input.clear();
      _attach.clear();
    });
    _toBottom();
    try {
      final history = [for (final m in _msgs.length > 12 ? _msgs.sublist(_msgs.length - 13, _msgs.length - 1) : _msgs.sublist(0, _msgs.length - 1)) AiTurn(m.role, m.content)];
      final r = await s.healthAi.ask(question, history: history, includeHistory: s.state.aiShareHistory, module: 'Furkan AI sohbet', attachments: atts);
      final reply = AiMessage(convId: _convId, role: 'assistant', content: r.text, provider: r.provider);
      await repo.addMessage(reply);
      setState(() => _msgs.add(reply));
      _toBottom();
    } on AiException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
      _loadConvs();
    }
  }

  Future<void> _pick({bool camera = false}) async {
    try {
      final f = camera ? await context.services.files.takePhoto() : await context.services.files.pickDocument();
      if (f == null) return;
      if (f.isImage) {
        final q = FileService.assessQuality(f.bytes);
        if (!q.ok && mounted) toast(context, 'Görüntü kalitesi düşük olabilir: ${q.issues.join(' ')}');
      }
      setState(() => _attach.add(f));
    } on FileTooLarge catch (e) {
      toast(context, e.toString(), error: true);
    }
  }

  Future<void> _voice() async {
    final r = await context.read<SttService>().listenOnce();
    if (r != null && r.isNotEmpty) {
      _input.text = r;
      setState(() {});
    }
  }

  Future<void> _memory() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HealthMemoryScreen()));
  }

  Widget _sidebar() {
    final t = Theme.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)), onPressed: () => _open(null), icon: const Icon(Icons.add_comment_rounded), label: const Text('Yeni sohbet')),
      ),
      Expanded(
        child: _convs.isEmpty
            ? Center(child: Text('Önceki sohbet yok', style: t.textTheme.bodySmall))
            : ListView(children: [
                for (final c in _convs)
                  ListTile(
                    selected: c.id == _convId,
                    leading: const Icon(Icons.chat_bubble_outline_rounded),
                    title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(TrFormat.relative(c.updatedAt)),
                    onTap: () {
                      _open(c.id);
                      if (!isWide(context)) Navigator.maybePop(context);
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      onPressed: () async {
                        if (!await confirm(context, title: 'Sohbet silinsin mi?', message: c.title, ok: 'Sil', danger: true)) return;
                        await context.repo.deleteConversation(c.id!);
                        if (_convId == c.id) _open(null);
                        _loadConvs();
                      },
                    ),
                  ),
              ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context) && !widget.embedded || MediaQuery.sizeOf(context).width >= 1200;
    final t = Theme.of(context);
    final stt = context.watch<SttService>();
    final chat = Column(children: [
      Expanded(
        child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          if (_msgs.isEmpty) _welcome(),
          for (final m in _msgs) _bubble(m),
          if (_crisis) const Padding(padding: EdgeInsets.only(bottom: 10), child: CrisisCard()),
          if (_emergency) const Padding(padding: EdgeInsets.only(bottom: 10), child: EmergencyCard()),
          if (_busy) const Padding(padding: EdgeInsets.only(bottom: 10), child: BusyOverlay(message: 'Furkan AI yanıt hazırlıyor…')),
          if (_error != null) InfoBanner(_error!, kind: BannerKind.warning, title: 'AI şu anda kullanılamıyor'),
        ]),
      ),
      if (_attach.isNotEmpty)
        SizedBox(
          height: 56,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final a in _attach)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InputChip(avatar: Icon(a.isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded), label: Text(a.name, overflow: TextOverflow.ellipsis), onDeleted: () => setState(() => _attach.remove(a))),
              ),
          ]),
        ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            PopupMenuButton<String>(
              tooltip: 'Ekle',
              icon: const Icon(Icons.attach_file_rounded),
              onSelected: (v) => v == 'cam' ? _pick(camera: true) : _pick(),
              itemBuilder: (_) => [
                if (Platform.isAndroid) const PopupMenuItem(value: 'cam', child: ListTile(leading: Icon(Icons.photo_camera_rounded), title: Text('Fotoğraf çek'))),
                const PopupMenuItem(value: 'file', child: ListTile(leading: Icon(Icons.upload_file_rounded), title: Text('Fotoğraf veya PDF seç'))),
              ],
            ),
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _busy ? null : _send(),
                decoration: InputDecoration(hintText: stt.listening ? (stt.partial.isEmpty ? 'Dinleniyor…' : stt.partial) : 'Sağlıkla ilgili sorunuzu yazın…'),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(tooltip: 'Sesle yaz', onPressed: stt.listening ? stt.stop : _voice, icon: Icon(stt.listening ? Icons.stop_circle_rounded : Icons.mic_rounded, color: stt.listening ? AppColors.danger : null)),
            IconButton.filled(onPressed: _busy ? null : _send, icon: const Icon(Icons.send_rounded)),
          ]),
        ),
      ),
    ]);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.purple, AppColors.turquoise]), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Furkan AI Asistan'),
            Text(context.services.ai.lastProvider ?? 'Ücretsiz AI sağlayıcıları', style: t.textTheme.bodySmall),
          ]),
        ]),
        actions: [
          IconButton(tooltip: 'Sağlık hafızası', onPressed: _memory, icon: const Icon(Icons.psychology_alt_rounded)),
          if (!wide)
            Builder(builder: (c) => IconButton(tooltip: 'Sohbet geçmişi', onPressed: () => Scaffold.of(c).openEndDrawer(), icon: const Icon(Icons.history_rounded))),
        ],
      ),
      endDrawer: wide ? null : Drawer(child: SafeArea(child: _sidebar())),
      body: wide
          ? Row(children: [
              SizedBox(width: 290, child: DecoratedBox(decoration: BoxDecoration(border: Border(right: BorderSide(color: t.colorScheme.outlineVariant))), child: _sidebar())),
              Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: chat))),
            ])
          : chat,
    );
  }

  Widget _welcome() {
    final t = Theme.of(context);
    final st = context.watch<AppState>();
    final samples = [
      'Son tahlilimde ferritin düşük çıktı, bu ne anlama gelir?',
      'Tansiyonumu düşürmek için yaşam tarzında neler yapabilirim?',
      'Uykumu düzenlemek için bilimsel öneriler nelerdir?',
      'Metformin kullanırken nelere dikkat etmeliyim?',
      'Haftada kaç dakika egzersiz önerilir?',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      GradientHeader(
        title: 'Merhaba ${st.profile?.firstName ?? ''}, nasıl yardımcı olabilirim?',
        subtitle: 'Sağlık sorularınızı yanıtlar, tahlil ve belgelerinizi açıklar, kayıtlarınızı dikkate alırım. Teşhis koymam ve ilaç dozu önermem.',
        icon: Icons.auto_awesome_rounded,
        gradient: const LinearGradient(colors: [AppColors.navy, AppColors.purple, AppColors.turquoise]),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final s in samples)
          ActionChip(
            label: Text(s),
            onPressed: () {
              _input.text = s;
              _send();
            },
          ),
      ]),
      const SizedBox(height: 12),
      Text(st.aiShareHistory ? 'Yanıtlarda sağlık geçmişiniz (izin verdiğiniz ölçüde) dikkate alınır.' : 'Sağlık geçmişi paylaşımı kapalı.', style: t.textTheme.bodySmall),
      const SizedBox(height: 12),
    ]);
  }

  Widget _bubble(AiMessage m) {
    final t = Theme.of(context);
    if (m.role == 'assistant') return Padding(padding: const EdgeInsets.only(bottom: 12, right: 24), child: AiAnswerCard(text: m.content, provider: m.provider, title: 'Furkan AI'));
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, left: 48),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.navy2, borderRadius: BorderRadius.circular(18).copyWith(bottomRight: const Radius.circular(4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          SelectableText(m.content, style: const TextStyle(color: Colors.white, height: 1.4)),
          for (final a in m.attachments)
            Padding(padding: const EdgeInsets.only(top: 6), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.attach_file_rounded, size: 14, color: Colors.white70), Text(a.split(Platform.pathSeparator).last.replaceFirst(RegExp(r'^\d+_'), ''), style: const TextStyle(color: Colors.white70, fontSize: 12))])),
          Text(TrFormat.time(m.at), style: t.textTheme.labelSmall?.copyWith(color: Colors.white54)),
        ]),
      ),
    );
  }
}

/// Kişisel sağlık hafızası: AI yanıtlarında dikkate alınan kullanıcı notları.
class HealthMemoryScreen extends StatefulWidget {
  const HealthMemoryScreen({super.key});
  @override
  State<HealthMemoryScreen> createState() => _HealthMemoryScreenState();
}

class _HealthMemoryScreenState extends State<HealthMemoryScreen> {
  List<Map<String, Object?>> _items = [];
  final _c = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = await context.repo.memory();
    if (mounted) setState(() => _items = m);
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Kişisel sağlık hafızası',
      icon: Icons.psychology_alt_rounded,
      color: AppColors.purple,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const InfoBanner('Buraya eklediğiniz notlar (ör. "laktoz intoleransım var", "sabahları baş dönmesi yaşıyorum") AI yanıtlarında bağlam olarak kullanılır. '
            'Profil, ilaç ve alerji bilgileriniz zaten otomatik dikkate alınır.'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _c, decoration: const InputDecoration(hintText: 'Yeni sağlık notu'))),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: () async {
              if (_c.text.trim().isEmpty) return;
              await context.repo.addMemory(_c.text.trim());
              _c.clear();
              _load();
            },
            icon: const Icon(Icons.add_rounded),
          ),
        ]),
        const SizedBox(height: 12),
        if (_items.isEmpty) const EmptyState(icon: Icons.psychology_alt_outlined, title: 'Hafıza boş'),
        for (final e in _items)
          Card(
            child: ListTile(
              leading: const Icon(Icons.bookmark_rounded, color: AppColors.purple),
              title: Text(e['fact'] as String),
              subtitle: Text(TrFormat.dateTime(DateTime.parse(e['created_at'] as String))),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  await context.repo.deleteMemory(e['id'] as int);
                  _load();
                },
              ),
            ),
          ),
      ]),
    );
  }
}
