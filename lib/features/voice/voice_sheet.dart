import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/services/speech_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/metrics.dart';
import '../ai/ai_chat_screen.dart';
import '../analytics/analytics_screen.dart';
import '../lab/lab_screen.dart';
import '../meds/meds_screen.dart';
import '../registry.dart';
import '../search/search_screen.dart';
import '../vitals/vitals_screen.dart';
import 'voice_parser.dart';

Future<void> showVoiceSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: const VoiceSheet()),
    );

VoiceParser buildVoiceParser() => VoiceParser([for (final m in ModuleRegistry.modules) VoiceModuleRef(m.key, m.title, m.keywords)]);

/// Ultimate Voice Control — Türkçe sesli veri girişi, arama, modül kontrolü, AI sohbeti ve sesli rapor.
class VoiceSheet extends StatefulWidget {
  const VoiceSheet({super.key});
  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> {
  final _text = TextEditingController();
  VoiceIntent? _intent;
  final _parser = buildVoiceParser();
  String? _result;

  static const examples = ['Bugünkü kilomu kaydet 72,5', 'Tansiyonum 13\'e 8', 'Son kan tahlilimi açıkla', 'İlaçlarımı bugün aldım', 'Son üç aylık sağlık gelişimimi göster', 'Kalp sağlığı merkezini aç', 'İki bardak su içtim', 'Sağlık özetimi oku'];

  Future<void> _listen() async {
    final stt = context.read<SttService>();
    final r = await stt.listenOnce();
    if (r != null && r.trim().isNotEmpty) {
      _text.text = r;
      _parse();
    }
  }

  void _parse() => setState(() {
        _intent = _text.text.trim().isEmpty ? null : _parser.parse(_text.text);
        _result = null;
      });

  Future<void> _execute() async {
    final i = _intent;
    if (i == null) return;
    if (i.needsConfirmation && !await confirm(context, title: 'Onaylıyor musunuz?', message: '${i.description}\n\nAlgılanan: "${_text.text}"', ok: 'Evet, uygula')) return;
    if (!mounted) return;
    final s = context.services;
    final nav = Navigator.of(context);
    switch (i) {
      case RecordMeasurementIntent(:final type, :final value, :final value2):
        if (value == null) {
          nav.pop();
          await showAddMeasurement(context, type);
          return;
        }
        final def = Metrics.byKey(type)!;
        if (value < def.min || value > def.max || (type == 'bp' && (value2 == null || value2 >= value))) {
          setState(() => _result = 'Değer geçerli aralıkta değil veya eksik algılandı. Lütfen tekrar söyleyin ya da elle girin.');
          return;
        }
        await s.repo.addMeasurement(Measurement(type: type, value: value, value2: value2, unit: def.unit, at: DateTime.now(), source: 'ses'));
        s.state.touch();
        final warn = Metrics.urgentWarning(type, value, value2);
        setState(() => _result = '${def.label} kaydedildi.${warn != null ? '\n⚠ $warn' : ''}');
        await s.tts.speak('${def.label} kaydedildi.');
      case MedsTakenIntent():
        final doses = await DoseItem.forDay(s.repo, DateTime.now());
        final due = doses.where((d) => d.status == null && d.at.isBefore(DateTime.now().add(const Duration(minutes: 60)))).toList();
        for (final d in due) {
          await s.repo.logDose(d.med.id!, d.at, 'alindi');
        }
        s.state.touch();
        setState(() => _result = due.isEmpty ? 'İşaretlenecek bekleyen doz bulunamadı.' : '${due.length} doz alındı olarak işaretlendi: ${due.map((d) => '${d.med.name} ${TrFormat.time(d.at)}').join(', ')}');
        await s.tts.speak(due.isEmpty ? 'Bekleyen doz yok.' : '${due.length} doz işaretlendi.');
      case WaterIntent(:final ml):
        await s.repo.addWater(ml);
        s.state.touch();
        setState(() => _result = '${ml.round()} ml su eklendi.');
      case ExplainLabIntent():
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => const LabScreen(autoExplainLatest: true)));
      case ShowProgressIntent(:final days):
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => AnalyticsScreen(initialDays: days)));
      case OpenModuleIntent(:final moduleKey):
        nav.pop();
        ModuleRegistry.open(context, moduleKey);
      case SearchIntent(:final query):
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => SearchScreen(initial: query)));
      case ReadSummaryIntent():
        final text = await spokenSummary(s);
        setState(() => _result = text);
        await s.tts.speak(text);
      case AskAiIntent(:final question):
        nav.pop();
        nav.push(MaterialPageRoute(builder: (_) => AiChatScreen(initialQuestion: question)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final stt = context.watch<SttService>();
    final t = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (c, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Text('Sesli kontrol', style: t.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('Türkçe konuşun veya yazın. Sağlık verisi değişikliklerinde onay istenir.', style: t.textTheme.bodySmall),
        const SizedBox(height: 18),
        Center(
          child: GestureDetector(
            onTap: stt.listening ? stt.stop : _listen,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: stt.listening ? 116 : 100,
              height: stt.listening ? 116 : 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: stt.listening ? [AppColors.danger, AppColors.pink] : [AppColors.turquoiseDark, AppColors.turquoise]),
                boxShadow: [BoxShadow(color: (stt.listening ? AppColors.danger : AppColors.turquoise).withValues(alpha: 0.4), blurRadius: stt.listening ? 30 : 16)],
              ),
              child: Icon(stt.listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 48),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(child: Text(stt.listening ? (stt.partial.isEmpty ? 'Dinleniyor…' : stt.partial) : 'Konuşmak için dokunun')),
        if (stt.error != null) Padding(padding: const EdgeInsets.only(top: 10), child: InfoBanner('${stt.error} Komutu aşağıya yazarak da kullanabilirsiniz.', kind: BannerKind.warning)),
        const SizedBox(height: 16),
        TextField(
          controller: _text,
          onChanged: (_) => _parse(),
          decoration: InputDecoration(labelText: 'Algılanan / yazılan komut', suffixIcon: IconButton(icon: const Icon(Icons.clear_rounded), onPressed: () {
            _text.clear();
            _parse();
          })),
        ),
        const SizedBox(height: 12),
        if (_intent != null)
          AppCard(
            borderColor: AppColors.turquoise,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.bolt_rounded, color: AppColors.turquoise),
                const SizedBox(width: 8),
                Expanded(child: Text(_intent!.description, style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 10),
              FilledButton.icon(onPressed: _execute, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Uygula')),
            ]),
          ),
        if (_result != null) Padding(padding: const EdgeInsets.only(top: 12), child: InfoBanner(_result!, kind: BannerKind.success)),
        const SectionTitle('Örnek komutlar'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in examples)
            ActionChip(label: Text(e), onPressed: () {
              _text.text = e;
              _parse();
            }),
        ]),
      ]),
    );
  }
}

/// Sesli rapor anlatımı için kısa sağlık özeti metni (yerel verilerden).
Future<String> spokenSummary(Services s) async {
  final repo = s.repo;
  final parts = <String>[];
  final p = s.state.profile;
  parts.add('Merhaba ${p?.firstName ?? ''}. ${TrFormat.longDate(DateTime.now())} için sağlık özetiniz.');
  final w = await repo.latest('weight');
  if (w != null) parts.add('Son kilonuz ${TrFormat.num(w.value)} kilogram, ${TrFormat.relative(w.at)} kaydedildi.');
  final bp = await repo.latest('bp');
  if (bp != null) parts.add('Son tansiyonunuz ${bp.value.round()}\'e ${bp.value2?.round()}. Sınıflama: ${Metrics.bpClass(bp.value, bp.value2 ?? 0).$1}.');
  final g = await repo.latest('glucose');
  if (g != null) parts.add('Son kan şekeriniz ${g.value.round()} miligram desilitre.');
  final doses = await DoseItem.forDay(repo, DateTime.now());
  if (doses.isNotEmpty) parts.add('Bugün ${doses.length} ilaç dozunuzun ${doses.where((d) => d.status == 'alindi').length} tanesini aldınız.');
  final water = await repo.waterOn(DateTime.now());
  parts.add('Bugün ${water.round()} mililitre su içtiniz.');
  final appts = await repo.appointments(upcomingOnly: true);
  if (appts.isNotEmpty) parts.add('Yaklaşan randevunuz: ${appts.first.title}, ${TrFormat.dateTime(appts.first.dateTime)}.');
  return parts.join(' ');
}
