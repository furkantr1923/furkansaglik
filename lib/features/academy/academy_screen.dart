import 'package:flutter/material.dart';

import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/narration.dart';
import '../../core/widgets/ui.dart';
import '../../data/academy_content.dart';
import '../registry.dart';

/// Tıp Akademisi: dersler, sesli anlatım + altyazı, mini sınavlar, ilerleme ve kişisel öğrenme programı.
class AcademyScreen extends StatefulWidget {
  const AcademyScreen({super.key});
  @override
  State<AcademyScreen> createState() => _AcademyScreenState();
}

class AcademyPlanner {
  AcademyPlanner._();

  /// Profil ve kronik hastalıklara göre önerilen dersler (tamamlanmamış olanlar önce).
  static List<Lesson> recommend({required int? age, required bool smoker, required List<String> chronic, required Set<String> completed}) {
    final keys = <String>[];
    bool has(String s) => chronic.any((c) => TrFormat.fold(c).contains(TrFormat.fold(s)));
    if (has('tansiyon') || has('hipertansiyon')) keys.add('tansiyon');
    if (has('diyabet') || has('şeker')) keys.addAll(['diyabet', 'bobrek_testleri']);
    if (has('kolesterol') || has('kalp')) keys.addAll(['kolesterol', 'kalp_krizi']);
    if (has('böbrek')) keys.add('bobrek_testleri');
    if (has('kaygı') || has('anksiyete') || has('depresyon') || has('uykusuzluk')) keys.addAll(['stres', 'uyku']);
    if (smoker) keys.add('kalp_krizi');
    if ((age ?? 0) >= 40) keys.addAll(['tansiyon', 'kolesterol', 'diyabet']);
    if ((age ?? 0) >= 50) keys.addAll(['yetiskin_asilari', 'inme']);
    // herkes için temel ilk yardım
    keys.addAll(['tyd', 'inme', 'kalp_krizi', 'saglikli_tabak', 'hareket', 'akilci_ilac']);
    final seen = <String>{};
    final out = <Lesson>[];
    for (final k in keys) {
      if (!seen.add(k) || completed.contains(k)) continue;
      final l = AcademyContent.byKey(k);
      if (l != null) out.add(l);
    }
    return out.take(5).toList();
  }
}

class _AcademyScreenState extends State<AcademyScreen> {
  Map<String, Map<String, Object?>> _progress = {};
  List<Lesson> _recommended = [];
  String? _cat;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.repo;
    final p = await repo.academyProgress();
    final chronic = await repo.conditions('kronik');
    final profile = context.services.state.profile;
    final completed = {for (final e in p.entries) if (e.value['completed_at'] != null) e.key};
    if (!mounted) return;
    setState(() {
      _progress = p;
      _recommended = AcademyPlanner.recommend(age: profile?.age, smoker: profile?.smoker ?? false, chronic: chronic.map((c) => c.name).toList(), completed: completed);
    });
  }

  bool _done(String k) => _progress[k]?['completed_at'] != null;

  Future<void> _open(Lesson l) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LessonScreen(lesson: l)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final total = AcademyContent.lessons.length;
    final done = AcademyContent.lessons.where((l) => _done(l.key)).length;
    final q = TrFormat.fold(_q);
    final list = AcademyContent.lessons.where((l) {
      if (_cat != null && l.category != _cat) return false;
      if (q.isEmpty) return true;
      return TrFormat.fold('${l.title} ${l.summary} ${l.tags.join(' ')}').contains(q);
    }).toList();
    final quizzes = _progress.values.where((e) => e['quiz_total'] != null).toList();
    final avg = quizzes.isEmpty ? null : quizzes.map((e) => (e['quiz_score'] as int) / (e['quiz_total'] as int)).reduce((a, b) => a + b) / quizzes.length;

    return ModuleScaffold(
      title: 'Tıp Akademisi',
      subtitle: 'Sesli dersler, sınavlar, kişisel program',
      icon: Icons.school_rounded,
      color: CategoryColors.education,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppCard(
          child: Row(children: [
            RingProgress(value: total == 0 ? 0 : done / total, color: CategoryColors.education, center: Text('$done/$total', style: const TextStyle(fontWeight: FontWeight.w800))),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Öğrenme ilerlemen', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('$done ders tamamlandı${avg == null ? '' : ' • sınav ortalaması %${(avg * 100).round()}'}'),
                const SizedBox(height: 4),
                Text('Her ders 4–7 dakika; sesli dinleyebilir, altyazıyla takip edebilirsin.', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ]),
        ),
        if (_recommended.isNotEmpty) ...[
          const SectionTitle('Senin için önerilen program', icon: Icons.route_rounded),
          SizedBox(
            height: 132,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final (i, l) in _recommended.indexed)
                SizedBox(
                  width: 250,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: AppCard(
                      onTap: () => _open(l),
                      gradient: LinearGradient(colors: [CategoryColors.education.withValues(alpha: 0.18), AppColors.turquoise.withValues(alpha: 0.10)]),
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i + 1}. adım • ${l.minutes} dk', style: Theme.of(context).textTheme.labelSmall),
                        const SizedBox(height: 4),
                        Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Text(l.category, style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
          Text('Program; yaşına, sigara durumuna ve profildeki kronik hastalıklarına göre hazırlanır. Veriler cihazdan çıkmaz.', style: Theme.of(context).textTheme.bodySmall),
        ],
        const SectionTitle('Tüm dersler', icon: Icons.menu_book_rounded),
        TextField(onChanged: (v) => setState(() => _q = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Ders ara (ör. tansiyon, ilk yardım)')),
        const SizedBox(height: 8),
        SizedBox(
          height: 42,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: const Text('Tümü'), selected: _cat == null, onSelected: (_) => setState(() => _cat = null))),
            for (final c in AcademyContent.categories)
              if (AcademyContent.lessons.any((l) => l.category == c))
                Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(c), selected: _cat == c, onSelected: (_) => setState(() => _cat = c))),
          ]),
        ),
        const SizedBox(height: 8),
        for (final l in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              onTap: () => _open(l),
              child: Row(children: [
                CircleAvatar(
                  backgroundColor: (_done(l.key) ? AppColors.success : CategoryColors.education).withValues(alpha: 0.15),
                  child: Icon(_done(l.key) ? Icons.check_rounded : Icons.play_lesson_rounded, color: _done(l.key) ? AppColors.success : CategoryColors.education),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(l.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      '${l.category} • ${l.level} • ${l.minutes} dk${_progress[l.key]?['quiz_total'] != null ? ' • sınav ${_progress[l.key]!['quiz_score']}/${_progress[l.key]!['quiz_total']}' : ''}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => showAskAi(context, module: 'Tıp Akademisi', initial: 'Bana şu konuyu 5 maddede, sade dille öğret ve sonunda 3 soruluk mini sınav hazırla: ', hint: 'Ör. Tiroid bezi ne işe yarar?'),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('İstediğin konuda Furkan AI\'dan mini ders iste'),
        ),
        const DisclaimerText(text: 'Dersler genel sağlık okuryazarlığı içindir; kişisel tanı ve tedavi için hekiminize danışın.'),
      ]),
    );
  }
}

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.lesson});
  final Lesson lesson;
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late final _narr = NarrationController(widget.lesson.sections, onStep: (_) {
    if (mounted) setState(() {});
  });
  final _seen = <int>{0};

  @override
  void initState() {
    super.initState();
    _narr.addListener(() => _seen.add(_narr.index));
  }

  @override
  void dispose() {
    _narr.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    await context.repo.saveAcademy(widget.lesson.key, completed: true);
    if (mounted) toast(context, 'Ders tamamlandı olarak işaretlendi.');
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lesson;
    final allSeen = _seen.length >= l.sections.length;
    return ModuleScaffold(
      title: l.title,
      subtitle: '${l.category} • ${l.minutes} dk',
      icon: Icons.school_rounded,
      color: CategoryColors.education,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppCard(
          color: const Color(0xFF0E1B2E),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Row(children: [
              Icon(Icons.headphones_rounded, color: Colors.white70),
              SizedBox(width: 8),
              Text('Sesli anlatım ve altyazı', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 10),
            NarrationBar(controller: _narr, dark: true),
          ]),
        ),
        const SectionTitle('Ders metni'),
        for (var i = 0; i < l.sections.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _narr.goTo(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: i == _narr.index ? AppColors.turquoise.withValues(alpha: 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: i == _narr.index ? AppColors.turquoise : Colors.transparent),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i + 1}.  ', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.turquoise)),
                Expanded(child: Text(l.sections[i], style: const TextStyle(height: 1.45))),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (l.quiz.isNotEmpty)
            FilledButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizScreen(lesson: l)));
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.quiz_rounded),
              label: Text('Mini sınav (${l.quiz.length} soru)'),
            ),
          OutlinedButton.icon(onPressed: _complete, icon: Icon(allSeen ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded), label: const Text('Tamamlandı olarak işaretle')),
          if (l.module != null && ModuleRegistry.byKey(l.module!) != null)
            TextButton.icon(onPressed: () => ModuleRegistry.open(context, l.module!), icon: const Icon(Icons.open_in_new_rounded), label: Text('${ModuleRegistry.byKey(l.module!)!.title} modülüne git')),
          TextButton.icon(onPressed: () => showAskAi(context, module: 'Tıp Akademisi', initial: '"${l.title}" dersi hakkında bir sorum var: '), icon: const Icon(Icons.auto_awesome_rounded), label: const Text('Soru sor')),
        ]),
        const SizedBox(height: 12),
        SourceList(l.sources),
      ]),
    );
  }
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.lesson});
  final Lesson lesson;
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int _i = 0, _score = 0;
  int? _picked;
  bool _finished = false;

  void _pick(int k) {
    if (_picked != null) return;
    setState(() {
      _picked = k;
      if (k == widget.lesson.quiz[_i].correct) _score++;
    });
  }

  Future<void> _next() async {
    if (_i < widget.lesson.quiz.length - 1) {
      setState(() {
        _i++;
        _picked = null;
      });
      return;
    }
    final total = widget.lesson.quiz.length;
    await context.repo.saveAcademy(widget.lesson.key, completed: _score * 2 >= total, score: _score, total: total);
    setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    final qs = widget.lesson.quiz;
    if (_finished) {
      final pass = _score * 2 >= qs.length;
      return ModuleScaffold(
        title: 'Sınav sonucu',
        icon: Icons.quiz_rounded,
        color: CategoryColors.education,
        body: Column(children: [
          const SizedBox(height: 24),
          RingProgress(value: _score / qs.length, size: 140, color: pass ? AppColors.success : AppColors.warning, center: Text('$_score/${qs.length}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
          const SizedBox(height: 16),
          Text(pass ? 'Tebrikler! Ders tamamlandı.' : 'Biraz daha tekrar faydalı olabilir.', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Derse dön')),
          TextButton(
            onPressed: () => setState(() {
              _i = 0;
              _score = 0;
              _picked = null;
              _finished = false;
            }),
            child: const Text('Tekrar çöz'),
          ),
        ]),
      );
    }
    final q = qs[_i];
    return ModuleScaffold(
      title: 'Mini sınav',
      subtitle: widget.lesson.title,
      icon: Icons.quiz_rounded,
      color: CategoryColors.education,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LinearProgressIndicator(value: (_i + 1) / qs.length, minHeight: 6, borderRadius: BorderRadius.circular(6)),
        const SizedBox(height: 16),
        Text('Soru ${_i + 1}/${qs.length}', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Text(q.question, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        for (var k = 0; k < q.options.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              onTap: () => _pick(k),
              borderColor: _picked == null
                  ? null
                  : k == q.correct
                      ? AppColors.success
                      : k == _picked
                          ? AppColors.danger
                          : null,
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(
                  _picked == null
                      ? Icons.radio_button_unchecked_rounded
                      : k == q.correct
                          ? Icons.check_circle_rounded
                          : k == _picked
                              ? Icons.cancel_rounded
                              : Icons.radio_button_unchecked_rounded,
                  color: _picked == null ? null : (k == q.correct ? AppColors.success : k == _picked ? AppColors.danger : null),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(q.options[k])),
              ]),
            ),
          ),
        if (_picked != null) ...[
          const SizedBox(height: 8),
          InfoBanner(q.explanation, title: _picked == q.correct ? 'Doğru!' : 'Doğru cevap: ${q.options[q.correct]}', kind: _picked == q.correct ? BannerKind.success : BannerKind.warning),
          const SizedBox(height: 12),
          FilledButton(onPressed: _next, child: Text(_i < qs.length - 1 ? 'Sonraki soru' : 'Sonucu gör')),
        ],
      ]),
    );
  }
}
