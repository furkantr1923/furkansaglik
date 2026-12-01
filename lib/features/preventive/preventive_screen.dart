import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/pdf_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import '../registry.dart';
import 'preventive_logic.dart';

class PreventiveScreen extends StatefulWidget {
  const PreventiveScreen({super.key});
  @override
  State<PreventiveScreen> createState() => _PreventiveScreenState();
}

class _PreventiveScreenState extends State<PreventiveScreen> {
  List<ScreeningStatus> _st = [];
  List<Vaccine> _vaccines = [];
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

  Future<void> _load() async {
    final p = context.read<AppState>().profile;
    if (p == null) return;
    final st = await PreventiveLogic(context.repo).evaluate(p);
    final vac = await context.repo.vaccines();
    if (mounted) {
      setState(() {
      _st = st;
      _vaccines = vac;
    });
    }
  }

  Future<void> _mark(ScreeningStatus s) async {
    final d = await pickDate(context, initial: DateTime.now(), last: DateTime.now());
    if (d == null || !mounted) return;
    await context.repo.markScreening(s.item.key, d);
    if (mounted) context.read<AppState>().touch();
    toast(context, '${s.item.title} kaydedildi');
  }

  Future<void> _pdf() async {
    final s = context.services;
    final applicable = _st.where((e) => e.status != ScreeningState.notApplicable).toList();
    final f = await s.pdf.build(title: 'Koruyucu Sağlık ve Check-Up Planı', profile: s.state.profile, sections: [
      PdfSection('Kontrol takvimi', table: [
        ['Kontrol', 'Durum', 'Son yapılış', 'Sıradaki'],
        for (final e in applicable)
          [e.item.title, switch (e.status) { ScreeningState.ok => 'Güncel', ScreeningState.due => 'Zamanı geldi', ScreeningState.never => 'Kayıt yok', _ => '' }, TrFormat.date(e.last), TrFormat.date(e.next)],
      ]),
      PdfSection('Aşı kayıtları', table: [
        ['Aşı', 'Tarih', 'Doz', 'Sonraki'],
        for (final v in _vaccines) [v.name, TrFormat.date(v.date), v.dose ?? '', TrFormat.date(v.nextDate)],
      ]),
      PdfSection('Kaynaklar', bullets: {for (final e in applicable) '${e.item.source.name} — ${e.item.source.url}'}.toList()),
    ]);
    await s.files.share(f.path, text: 'Check-up planım');
  }

  @override
  Widget build(BuildContext context) {
    final applicable = _st.where((e) => e.status != ScreeningState.notApplicable).toList();
    final ok = applicable.where((e) => e.status == ScreeningState.ok).length;
    final cats = <String>{for (final e in applicable) e.item.category};
    final t = Theme.of(context);
    return ModuleScaffold(
      title: 'Koruyucu Sağlık ve Check-Up',
      subtitle: 'Yaşa uygun kontroller ve aşı takvimi',
      icon: Icons.verified_rounded,
      color: CategoryColors.treatment,
      actions: [IconButton(tooltip: 'PDF rapor', onPressed: _st.isEmpty ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_rounded))],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppCard(
          child: Row(children: [
            RingProgress(value: applicable.isEmpty ? 0 : ok / applicable.length, size: 90, center: Text('%${applicable.isEmpty ? 0 : (ok * 100 / applicable.length).round()}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Check-up ilerlemesi', style: t.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Size uygun ${applicable.length} kontrolün $ok tanesi güncel. Liste yaş, cinsiyet, kronik hastalık ve aile öykünüze göre hazırlanır; gereksiz test önerilmez.'),
              ]),
            ),
          ]),
        ),
        for (final c in cats) ...[
          SectionTitle(c),
          for (final s in applicable.where((e) => e.item.category == c))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(s.item.title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                    switch (s.status) {
                      ScreeningState.ok => const StatusChip('Güncel', color: AppColors.success, icon: Icons.check_rounded),
                      ScreeningState.due => const StatusChip('Zamanı geldi', color: AppColors.warning, icon: Icons.schedule_rounded),
                      _ => const StatusChip('Kayıt yok', color: AppColors.info),
                    },
                  ]),
                  const SizedBox(height: 6),
                  Text(s.item.description, style: t.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Text(s.message, style: t.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  Text('Kaynak: ${s.item.source.name}', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _mark(s), icon: const Icon(Icons.event_available_rounded), label: const Text('Yapıldı olarak işaretle'))),
                ]),
              ),
            ),
        ],
        SectionTitle('Aşı kayıtları', action: 'Profilde düzenle', onAction: () => ModuleRegistry.open(context, 'profile')),
        if (_vaccines.isEmpty)
          const AppCard(child: Text('Aşı kaydı yok. Sağlık Profili > Aşılar bölümünden ekleyebilirsiniz.'))
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final v in _vaccines)
                ListTile(
                  leading: const Icon(Icons.vaccines_rounded, color: AppColors.turquoise),
                  title: Text(v.name),
                  subtitle: Text('${TrFormat.date(v.date)}${v.dose != null ? ' • ${v.dose}' : ''}${v.nextDate != null ? ' • sonraki: ${TrFormat.date(v.nextDate)}' : ''}'),
                ),
            ]),
          ),
        const DisclaimerText(text: 'Takvim bilgilendirme amaçlıdır. Hangi testin ne zaman yapılacağına aile hekiminiz veya ilgili uzman karar verir. Ücretsiz kanser taramaları için aile hekiminize veya KETEM\'e başvurabilirsiniz.'),
      ]),
    );
  }
}
