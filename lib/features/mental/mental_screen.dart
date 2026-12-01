import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/ai/health_ai.dart';
import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/services/speech_services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';

/// Mental sağlık ve iyi yaşam: duygu günlüğü, stres/kaygı takibi, nefes, meditasyon, rahatlama, güvenli destek sohbeti.
/// Klinik tanı veya psikoterapi iddiası yoktur.
class MentalScreen extends StatefulWidget {
  const MentalScreen({super.key});
  @override
  State<MentalScreen> createState() => _MentalScreenState();
}

class _MentalScreenState extends State<MentalScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this);
  List<MoodLog> _moods = [];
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

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = await context.repo.moods(since: DateTime.now().subtract(const Duration(days: 90)));
    if (mounted) setState(() => _moods = m);
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Mental Sağlık ve İyi Yaşam',
      subtitle: 'Duygu günlüğü, nefes, meditasyon',
      icon: Icons.self_improvement_rounded,
      color: AppColors.orange,
      scrollable: false,
      padding: EdgeInsets.zero,
      bottom: TabBar(controller: _tabs, isScrollable: true, tabAlignment: TabAlignment.start, tabs: const [Tab(text: 'Duygu günlüğü'), Tab(text: 'Nefes'), Tab(text: 'Meditasyon ve rahatlama'), Tab(text: 'Destek sohbeti')]),
      body: TabBarView(controller: _tabs, children: [_journal(), const BreathingTab(), const MeditationTab(), const SupportChatTab()]),
    );
  }

  static const moodEmoji = ['😞', '🙁', '😐', '🙂', '😄'];
  static const tags = ['İş', 'Okul', 'Aile', 'İlişki', 'Sağlık', 'Uyku', 'Para', 'Spor', 'Yalnızlık', 'Sosyal', 'Hava'];

  Widget _journal() {
    final t = Theme.of(context);
    final pts = [for (final m in _moods) SeriesPoint(m.at, m.mood.toDouble())];
    final stress = [for (final m in _moods) if (m.stress != null) SeriesPoint(m.at, m.stress!.toDouble())];
    final anx = [for (final m in _moods) if (m.anxiety != null) SeriesPoint(m.at, m.anxiety!.toDouble())];
    final tagCount = <String, int>{};
    for (final m in _moods.where((m) => m.mood <= 2)) {
      for (final tg in m.tags) {
        tagCount[tg] = (tagCount[tg] ?? 0) + 1;
      }
    }
    final topTags = tagCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
      const CrisisInfo(),
      const SizedBox(height: 12),
      FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: _addMood, icon: const Icon(Icons.add_reaction_rounded), label: const Text('Şu an nasıl hissediyorum?')),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Duygu durumu (1–5)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TrendChart(series: [ChartSeries(name: 'Duygu', points: pts, color: AppColors.orange)], minY: 0.5, maxY: 5.5, decimals: 0, height: 170),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Stres ve kaygı (0–10)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TrendChart(series: [ChartSeries(name: 'Stres', points: stress, color: AppColors.danger), ChartSeries(name: 'Kaygı', points: anx, color: AppColors.purple)], minY: 0, maxY: 10, decimals: 0, height: 170),
        ]),
      ),
      if (topTags.isNotEmpty) ...[
        const SizedBox(height: 12),
        AppCard(child: Text('Kendinizi kötü hissettiğiniz kayıtlarda en sık işaretlediğiniz konular: ${topTags.take(3).map((e) => '${e.key} (${e.value})').join(', ')}. Bu bir neden-sonuç ilişkisi göstermez; farkındalık içindir.')),
      ],
      const SectionTitle('Son kayıtlar'),
      if (_moods.isEmpty) const Text('Henüz kayıt yok.'),
      for (final m in _moods.reversed.take(30))
        Card(
          child: ListTile(
            leading: Text(moodEmoji[(m.mood - 1).clamp(0, 4)], style: const TextStyle(fontSize: 28)),
            title: Text(TrFormat.dateTime(m.at)),
            subtitle: Text([if (m.stress != null) 'Stres ${m.stress}', if (m.anxiety != null) 'Kaygı ${m.anxiety}', if (m.energy != null) 'Enerji ${m.energy}', ...m.tags, if (m.note != null) m.note!].join(' • ')),
            trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () async {
              await context.repo.deleteMood(m.id!);
              if (mounted) context.read<AppState>().touch();
            }),
          ),
        ),
      Text('Bu kayıtlar klinik bir değerlendirme değildir.', style: t.textTheme.bodySmall),
    ]);
  }

  Future<void> _addMood() async {
    var mood = 3.0, stress = 3.0, anx = 3.0, energy = 3.0;
    final sel = <String>{};
    final note = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Duygu kaydı', style: Theme.of(c).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (var i = 1; i <= 5; i++)
                  GestureDetector(
                    onTap: () => setS(() => mood = i.toDouble()),
                    child: AnimatedScale(scale: mood.round() == i ? 1.35 : 1, duration: const Duration(milliseconds: 200), child: Text(moodEmoji[i - 1], style: TextStyle(fontSize: 38, color: mood.round() == i ? null : Colors.black.withValues(alpha: 0.4)))),
                  ),
              ]),
              const SizedBox(height: 12),
              LabeledSlider(label: 'Stres', value: stress, onChanged: (v) => setS(() => stress = v), color: AppColors.danger),
              LabeledSlider(label: 'Kaygı', value: anx, onChanged: (v) => setS(() => anx = v), color: AppColors.purple),
              LabeledSlider(label: 'Enerji', value: energy, min: 1, max: 5, divisions: 4, onChanged: (v) => setS(() => energy = v), color: AppColors.success),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final tg in tags) FilterChip(label: Text(tg), selected: sel.contains(tg), onSelected: (v) => setS(() => v ? sel.add(tg) : sel.remove(tg)))]),
              const SizedBox(height: 10),
              TextField(controller: note, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Bugün neler oldu? (isteğe bağlı)')),
              if (HealthAi.detectCrisis(note.text)) const Padding(padding: EdgeInsets.only(top: 10), child: CrisisCard()),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
            ]),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await context.repo.addMood(MoodLog(at: DateTime.now(), mood: mood.round(), stress: stress.round(), anxiety: anx.round(), energy: energy.round(), tags: sel.toList(), note: note.text.trim().isEmpty ? null : note.text.trim()));
    if (!mounted) return;
    context.read<AppState>().touch();
    if (HealthAi.detectCrisis(note.text)) {
      showDialog(context: context, builder: (c) => const AlertDialog(content: CrisisCard()));
    }
  }
}

class CrisisInfo extends StatelessWidget {
  const CrisisInfo({super.key});
  @override
  Widget build(BuildContext context) {
    return const InfoBanner(
      'Kendinize veya başkasına zarar verme düşünceniz varsa ya da kendinizi güvende hissetmiyorsanız hemen 112\'yi arayın. '
      'Ruh sağlığı desteği için aile hekiminize veya bir psikiyatri polikliniğine başvurabilirsiniz.',
      kind: BannerKind.info,
      icon: Icons.favorite_rounded,
      title: 'Yardım almak bir güç göstergesidir',
    );
  }
}

/// Animasyonlu nefes rehberi.
class BreathingTab extends StatefulWidget {
  const BreathingTab({super.key});
  @override
  State<BreathingTab> createState() => _BreathingTabState();
}

class _BreathingTabState extends State<BreathingTab> with SingleTickerProviderStateMixin {
  static const patterns = {
    'Kutu nefesi (4-4-4-4)': [('Nefes al', 4), ('Tut', 4), ('Nefes ver', 4), ('Tut', 4)],
    '4-7-8 rahatlama': [('Nefes al', 4), ('Tut', 7), ('Nefes ver', 8)],
    'Diyafram nefesi (5-5)': [('Nefes al', 5), ('Nefes ver', 5)],
    'Uzun nefes verme (4-6)': [('Nefes al', 4), ('Nefes ver', 6)],
  };
  String _sel = patterns.keys.first;
  bool _running = false;
  int _phase = 0, _left = 0, _cycles = 0;
  Timer? _timer;
  late final _anim = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  bool _voice = false;

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _running = true;
      _phase = 0;
      _cycles = 0;
    });
    _enter(0);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left <= 1) {
        final p = patterns[_sel]!;
        final next = (_phase + 1) % p.length;
        if (next == 0) _cycles++;
        _enter(next);
      } else {
        setState(() => _left--);
      }
    });
  }

  void _enter(int i) {
    final p = patterns[_sel]![i];
    setState(() {
      _phase = i;
      _left = p.$2;
    });
    _anim.duration = Duration(seconds: p.$2);
    if (p.$1 == 'Nefes al') _anim.forward(from: 0);
    if (p.$1 == 'Nefes ver') _anim.reverse(from: 1);
    if (_voice) context.read<TtsService>().speak(p.$1);
  }

  void _stop() {
    _timer?.cancel();
    _anim.stop();
    setState(() => _running = false);
    if (_cycles >= 1) context.repo.setTaskDone(DateTime.now(), 'breath', true);
  }

  @override
  Widget build(BuildContext context) {
    final p = patterns[_sel]!;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in patterns.keys) ChoiceChip(label: Text(k), selected: _sel == k, onSelected: _running ? null : (_) => setState(() => _sel = k)),
      ]),
      SwitchListTile(value: _voice, onChanged: (v) => setState(() => _voice = v), title: const Text('Sesli yönlendirme')),
      const SizedBox(height: 10),
      Center(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (c, _) {
            final v = Curves.easeInOut.transform(_anim.value);
            final size = 140 + 120 * v;
            return SizedBox(
              width: 280,
              height: 280,
              child: Stack(alignment: Alignment.center, children: [
                Container(width: 270, height: 270, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.turquoise.withValues(alpha: 0.3), width: 2))),
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [AppColors.turquoiseLight.withValues(alpha: 0.9), AppColors.turquoise.withValues(alpha: 0.5)]),
                    boxShadow: [BoxShadow(color: AppColors.turquoise.withValues(alpha: 0.4), blurRadius: 30 * v + 10)],
                  ),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_running ? p[_phase].$1 : 'Hazır', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                  if (_running) Text('$_left', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
              ]),
            );
          },
        ),
      ),
      const SizedBox(height: 12),
      Center(child: Text('Tamamlanan döngü: $_cycles')),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _running ? _stop : _start, icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded), label: Text(_running ? 'Bitir' : 'Başla')),
      const SizedBox(height: 12),
      const InfoBanner('Yavaş ve kontrollü nefes, stres anında bedeni sakinleştirmeye yardımcı olabilir. Baş dönmesi hissederseniz normal nefese dönün. Solunum hastalığınız varsa tempoyu hekiminizin önerisine göre ayarlayın.'),
    ]);
  }
}

/// Zamanlayıcılı meditasyon ve sesli rahatlama çalışmaları.
class MeditationTab extends StatefulWidget {
  const MeditationTab({super.key});
  @override
  State<MeditationTab> createState() => _MeditationTabState();
}

class _MeditationTabState extends State<MeditationTab> {
  static const scripts = {
    'Farkındalık nefesi (5 dk)': 'Rahat bir pozisyonda oturun ve gözlerinizi kapatın. Dikkatinizi nefesinize verin. Burnunuzdan giren serin havayı ve çıkan ılık havayı fark edin. '
        'Zihniniz dağıldığında bunu nazikçe fark edin ve dikkatinizi yeniden nefesinize getirin. Yargılamadan, sadece gözlemleyin. Her nefeste biraz daha gevşeyin.',
    'Beden taraması (8 dk)': 'Sırt üstü uzanın. Dikkatinizi ayak parmaklarınıza getirin; orada hissettiğiniz her şeyi fark edin. Sonra ayak bileklerinize, baldırlarınıza, dizlerinize… '
        'Dikkatinizi yavaşça yukarı taşıyın: kalçalar, karın, göğüs, sırt, omuzlar, kollar, eller, boyun ve yüz. Gergin bir bölge fark ederseniz o bölgeye nefes verdiğinizi hayal edin ve gevşemesine izin verin.',
    'Aşamalı kas gevşetme (10 dk)': 'Ellerinizi yumruk yapın, beş saniye sıkın… ve bırakın. Gevşemenin hissini fark edin. Şimdi omuzlarınızı kulaklarınıza doğru kaldırın, beş saniye tutun… ve bırakın. '
        'Yüz kaslarınızı sıkın… ve bırakın. Karın kaslarınızı sıkın… ve bırakın. Bacaklarınızı gerin… ve bırakın. Tüm bedeninizin ağırlaştığını ve gevşediğini hissedin.',
    'Güvenli yer imgelemesi (6 dk)': 'Gözlerinizi kapatın ve kendinizi güvende hissettiğiniz bir yer hayal edin. Gerçek ya da hayali olabilir. Etrafınızdaki renkleri, sesleri, kokuları fark edin. '
        'Burada sakin ve güvendesiniz. Bu huzur hissini bedeninizde nerede hissettiğinizi fark edin. İstediğiniz zaman bu yere geri dönebilirsiniz.',
  };
  String? _playing;
  int _minutes = 5, _left = 0;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _timer() {
    _t?.cancel();
    setState(() => _left = _minutes * 60);
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
        setState(() => _left = 0);
        context.read<TtsService>().speak('Meditasyon tamamlandı. Gözlerinizi yavaşça açabilirsiniz.');
      } else {
        setState(() => _left--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tts = context.watch<TtsService>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Sessiz meditasyon zamanlayıcısı', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          if (_left > 0)
            Center(child: Text('${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900)))
          else
            Wrap(spacing: 8, children: [for (final m in [3, 5, 10, 15, 20]) ChoiceChip(label: Text('$m dk'), selected: _minutes == m, onSelected: (_) => setState(() => _minutes = m))]),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: _left > 0 ? () {
            _t?.cancel();
            setState(() => _left = 0);
          } : _timer, icon: Icon(_left > 0 ? Icons.stop_rounded : Icons.timer_rounded), label: Text(_left > 0 ? 'Durdur' : 'Başlat')),
        ]),
      ),
      const SectionTitle('Sesli rehberli çalışmalar'),
      Row(children: [
        const Text('Konuşma hızı'),
        Expanded(child: Slider(value: tts.rate, min: 0.25, max: 0.8, divisions: 11, label: '${(tts.rate * 200).round()}%', onChanged: (v) => tts.setRate(v))),
      ]),
      for (final e in scripts.entries)
        Card(
          child: ExpansionTile(
            leading: Icon(_playing == e.key && tts.speaking ? Icons.graphic_eq_rounded : Icons.spa_rounded, color: AppColors.orange),
            title: Text(e.key),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              Text(e.value),
              const SizedBox(height: 8),
              Row(children: [
                FilledButton.tonalIcon(onPressed: () {
                  setState(() => _playing = e.key);
                  tts.speak(e.value);
                }, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Dinle')),
                const SizedBox(width: 8),
                OutlinedButton.icon(onPressed: tts.stop, icon: const Icon(Icons.stop_rounded), label: const Text('Durdur')),
              ]),
            ],
          ),
        ),
      if (!tts.available) const InfoBanner('Bu cihazda Türkçe metin okuma desteği bulunamadı. Metinleri okuyarak uygulayabilirsiniz.', kind: BannerKind.warning),
    ]);
  }
}

/// Güvenli AI destek sohbeti — kriz algılama yerel ve önceliklidir.
class SupportChatTab extends StatefulWidget {
  const SupportChatTab({super.key});
  @override
  State<SupportChatTab> createState() => _SupportChatTabState();
}

class _SupportChatTabState extends State<SupportChatTab> {
  final _c = TextEditingController();
  final List<AiTurn> _turns = [];
  bool _busy = false, _crisis = false;
  String? _err;

  static const _sys = 'Bu bölümde nazik, yargılamayan ve destekleyici bir dinleyicisin. Kısa yanıtlar ver, duyguları yansıt, kanıta dayalı başa çıkma '
      'yöntemleri (nefes, topraklama, düşünceleri yazma, sosyal destek, hareket) öner. Psikoterapi yaptığını veya tanı koyduğunu ASLA söyleme. '
      'Belirtiler uzun sürüyor veya işlevselliği etkiliyorsa bir ruh sağlığı uzmanına yönlendir. Kendine zarar verme veya intihar düşüncesi ifade edilirse '
      'yanıtının en başında hemen 112\'yi aramasını ve güvendiği biriyle iletişime geçmesini söyle.';

  Future<void> _send() async {
    final q = _c.text.trim();
    if (q.isEmpty) return;
    if (!await ensureAiConsent(context)) return;
    setState(() {
      _crisis = _crisis || HealthAi.detectCrisis(q);
      _turns.add(AiTurn('user', q));
      _c.clear();
      _busy = true;
      _err = null;
    });
    try {
      final s = context.services;
      final sys = '${await s.healthAi.system(includeHistory: false, moduleHint: 'Mental destek sohbeti')}\n\n$_sys';
      final r = await s.ai.complete(AiRequest(system: sys, messages: _turns, temperature: 0.6));
      setState(() => _turns.add(AiTurn('assistant', r.text)));
    } on AiException catch (e) {
      setState(() => _err = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const CrisisInfo(),
          const SizedBox(height: 10),
          if (_crisis) const CrisisCard(),
          for (final tr in _turns)
            Align(
              alignment: tr.role == 'user' ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                constraints: const BoxConstraints(maxWidth: 560),
                decoration: BoxDecoration(color: tr.role == 'user' ? AppColors.orange.withValues(alpha: 0.18) : Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
                child: tr.role == 'user' ? Text(tr.content) : RichMarkdown(tr.content),
              ),
            ),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
          if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: InfoBanner(_err!, kind: BannerKind.warning)),
          const DisclaimerText(text: 'Bu sohbet psikoterapi veya klinik değerlendirme değildir; sohbetler kaydedilmez.'),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
            Expanded(child: TextField(controller: _c, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Aklından geçenleri yazabilirsin…'), onSubmitted: (_) => _send())),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: _busy ? null : _send, icon: const Icon(Icons.send_rounded)),
          ]),
        ),
      ),
    ]);
  }
}

double clampD(double v, double a, double b) => math.max(a, math.min(b, v));
