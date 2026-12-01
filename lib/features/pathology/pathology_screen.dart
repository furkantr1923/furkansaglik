import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';
import '../anatomy/anatomy_screen.dart';

/// Hastalık ve patoloji: sağlıklı ve hastalıklı dokunun yan yana şematik karşılaştırması,
/// ilerleme (evre) kaydırıcısı, risk faktörleri, korunma ve genel tedavi yaklaşımları.
class PathologyScreen extends StatefulWidget {
  const PathologyScreen({super.key, this.initial = 'ateroskleroz'});
  final String initial;
  @override
  State<PathologyScreen> createState() => _PathologyScreenState();
}

class Disease {
  const Disease({
    required this.key,
    required this.title,
    required this.organ,
    required this.scene,
    required this.icon,
    required this.summary,
    required this.stages,
    required this.risks,
    required this.prevention,
    required this.treatment,
    required this.warning,
    required this.sources,
  });
  final String key, title, organ, scene, summary, warning;
  final IconData icon;
  final List<(String, String)> stages; // (evre adı, açıklama)
  final List<String> risks, prevention, treatment;
  final List<SourceRef> sources;
}

const diseases = <Disease>[
  Disease(
    key: 'ateroskleroz',
    title: 'Ateroskleroz (damar sertliği)',
    organ: 'Atardamarlar',
    scene: 'dolasim',
    icon: Icons.bloodtype_rounded,
    summary: 'Atardamar duvarında kolesterol, iltihap hücreleri ve bağ dokusundan oluşan plakların birikmesidir. Damar içi daralır, kan akışı azalır; plak yırtılırsa pıhtı oluşup kalp krizi veya inmeye yol açabilir.',
    stages: [
      ('Sağlıklı damar', 'Düz ve esnek iç yüzey (endotel), kan rahatça akar.'),
      ('Yağlı çizgilenme', 'LDL kolesterol damar duvarına girer, köpük hücreleri oluşur. Genellikle belirti vermez; gençlik yıllarında bile başlayabilir.'),
      ('Fibröz plak', 'Lipit çekirdeğin üzerini bağ dokusu kapağı örter, damar içi belirgin daralır. Efor sırasında göğüs ağrısı (angina) görülebilir.'),
      ('Komplike plak', 'İnce kapaklı plak yırtılabilir, üzerinde pıhtı oluşur ve damarı aniden tıkayabilir: kalp krizi veya inme. Bu bir acil durumdur — 112.'),
    ],
    risks: ['Yüksek LDL kolesterol', 'Yüksek tansiyon', 'Sigara', 'Diyabet', 'Hareketsizlik ve fazla kilo', 'Yaş ve erken yaşta aile öyküsü'],
    prevention: ['Sigarayı bırakmak', 'Haftada en az 150 dakika orta yoğunlukta egzersiz', 'Sebze, meyve, tam tahıl ve baklagil ağırlıklı beslenme; doymuş yağı azaltmak', 'Tansiyon, kolesterol ve kan şekerini düzenli kontrol ettirmek'],
    treatment: ['Yaşam tarzı değişiklikleri temel yaklaşımdır', 'Hekimin uygun gördüğü kolesterol, tansiyon ve kan sulandırıcı ilaçlar', 'İleri daralmalarda anjiyo, stent veya bypass ameliyatı'],
    warning: 'Göğüste baskı/ağrı, kola-çeneye yayılan ağrı, ani konuşma bozukluğu veya yüzde/kolda güç kaybı acil durumdur: hemen 112\'yi arayın.',
    sources: [
      SourceRef('NHLBI — Atherosclerosis', 'https://www.nhlbi.nih.gov/health/atherosclerosis'),
      SourceRef('WHO — Cardiovascular diseases (CVDs)', 'https://www.who.int/news-room/fact-sheets/detail/cardiovascular-diseases-(cvds)'),
    ],
  ),
  Disease(
    key: 'amfizem',
    title: 'Amfizem (KOAH)',
    organ: 'Akciğer alveolleri',
    scene: 'akciger',
    icon: Icons.air_rounded,
    summary: 'Hava keselerinin (alveollerin) duvarları hasar görüp birleşir. Gaz değişimi yüzeyi azalır, hava akciğerde hapsolur ve nefes darlığı gelişir. KOAH\'ın bir bileşenidir; en önemli nedeni sigaradır.',
    stages: [
      ('Sağlıklı alveoller', 'Üzüm salkımı gibi çok sayıda küçük hava kesesi; çok geniş gaz değişim yüzeyi.'),
      ('Erken hasar', 'Alveol duvarlarında incelme ve küçük birleşmeler. Çoğu zaman yalnızca eforla nefes darlığı.'),
      ('Orta evre', 'Keseler birleşerek büyür, yüzey alanı belirgin azalır. Günlük aktivitelerde nefes darlığı, öksürük.'),
      ('İleri evre', 'Büyük hava boşlukları (bül), akciğer esnekliği kaybolur. Dinlenmede bile nefes darlığı; oksijen tedavisi gerekebilir.'),
    ],
    risks: ['Sigara (pasif içicilik dahil)', 'İç ve dış ortam hava kirliliği, biyomas yakıt dumanı', 'Mesleki toz ve kimyasallar', 'Alfa-1 antitripsin eksikliği (genetik)'],
    prevention: ['Sigaraya hiç başlamamak veya bırakmak (Türkiye: ALO 171 Sigara Bırakma Danışma Hattı)', 'Mesleki maruziyette koruyucu maske', 'Grip ve pnömokok aşıları', 'Düzenli fiziksel aktivite'],
    treatment: ['Hasar geri döndürülemez; tedavi ilerlemeyi yavaşlatmayı ve yakınmaları azaltmayı amaçlar', 'Hekimin önerdiği nefes açıcı ve iltihap giderici inhaler ilaçlar', 'Pulmoner rehabilitasyon, gerekirse oksijen tedavisi'],
    warning: 'Dudaklarda morarma, konuşamayacak kadar nefes darlığı veya bilinç bulanıklığı acil durumdur: 112.',
    sources: [
      SourceRef('NHLBI — COPD', 'https://www.nhlbi.nih.gov/health/copd'),
      SourceRef('GOLD — Global Initiative for Chronic Obstructive Lung Disease', 'https://goldcopd.org/'),
    ],
  ),
  Disease(
    key: 'yagli_karaciger',
    title: 'Yağlı karaciğer (MASLD)',
    organ: 'Karaciğer',
    scene: 'sindirim',
    icon: Icons.local_dining_rounded,
    summary: 'Karaciğer hücrelerinde aşırı yağ birikmesidir. Yeni adıyla metabolik işlev bozukluğuyla ilişkili yağlı karaciğer hastalığı (MASLD). Bir kısım hastada iltihap (MASH), zamanla fibrozis ve siroza ilerleyebilir.',
    stages: [
      ('Sağlıklı karaciğer', 'Düzenli dizilmiş karaciğer hücreleri (hepatositler), az miktarda yağ.'),
      ('Basit yağlanma (steatoz)', 'Hücrelerde yağ damlacıkları birikir. Çoğu zaman belirtisizdir ve yaşam tarzı değişikliğiyle geri dönebilir.'),
      ('Steatohepatit (MASH)', 'Yağlanmaya iltihap ve hücre hasarı eklenir. Karaciğer enzimleri yükselebilir.'),
      ('Fibrozis → siroz', 'Hasar alanlarında bağ dokusu (skar) oluşur; ileri evrede karaciğer yapısı nodüllere bölünür (siroz) ve işlev kaybı gelişir.'),
    ],
    risks: ['Fazla kilo, özellikle bel çevresi', 'Tip 2 diyabet ve insülin direnci', 'Yüksek trigliserit', 'Hareketsizlik', 'Şekerli içecekler ve aşırı fruktoz'],
    prevention: ['Kilo fazlalığı varsa kademeli kilo kaybı (%7–10 kayıp iltihabı azaltabilir)', 'Düzenli egzersiz', 'Şekerli içecekleri ve işlenmiş gıdaları azaltmak', 'Alkolü sınırlamak/bırakmak'],
    treatment: ['Temel tedavi kilo kaybı ve yaşam tarzı değişikliğidir', 'Eşlik eden diyabet, kolesterol ve tansiyonun tedavisi', 'Fibrozis değerlendirmesi (FIB-4, elastografi) ve uzman takibi'],
    warning: 'Ciltte/gözde sarılık, karında şişlik, kanlı veya siyah dışkı acil değerlendirme gerektirir.',
    sources: [
      SourceRef('NIDDK — NAFLD & NASH', 'https://www.niddk.nih.gov/health-information/liver-disease/nafld-nash'),
      SourceRef('AASLD — MASLD Practice Guidance (2023)', 'https://www.aasld.org/practice-guidelines'),
    ],
  ),
  Disease(
    key: 'osteoporoz',
    title: 'Osteoporoz (kemik erimesi)',
    organ: 'Kemik dokusu',
    scene: 'iskelet',
    icon: Icons.accessibility_new_rounded,
    summary: 'Kemik kütlesinin azalması ve kemiğin iç yapısının (trabeküllerin) incelmesidir. Kemik kırılganlaşır; küçük düşmelerde bile kalça, omurga ve el bileği kırıkları olabilir. Kırık olana kadar genellikle belirti vermez.',
    stages: [
      ('Sağlıklı kemik', 'Sık ve kalın trabeküller; kemik mineral yoğunluğu T-skoru −1,0 ve üzeri.'),
      ('Osteopeni', 'Trabeküller incelmeye başlar. T-skoru −1,0 ile −2,5 arası.'),
      ('Osteoporoz', 'Trabeküllerin bir kısmı kopar, boşluklar büyür. T-skoru −2,5 ve altı.'),
      ('Ağır osteoporoz', 'Osteoporoza ek olarak kırılganlık kırığı gelişmiştir (ör. omurga çökme kırığı, boy kısalması).'),
    ],
    risks: ['Kadın cinsiyet ve menopoz', 'İleri yaş', 'Düşük vücut ağırlığı', 'Sigara ve aşırı alkol', 'Uzun süreli kortizon kullanımı', 'Düşük kalsiyum ve D vitamini, hareketsizlik', 'Ailede kalça kırığı öyküsü'],
    prevention: ['Yaşa uygun kalsiyum ve D vitamini alımı', 'Ağırlık taşıyan ve kas güçlendiren egzersizler', 'Sigara ve alkolden uzak durmak', 'Evde düşme risklerini azaltmak'],
    treatment: ['Hekim değerlendirmesiyle kemik yoğunluğu ölçümü (DEXA)', 'Hekimin uygun gördüğü kemik koruyucu ilaçlar', 'Düşme önleme ve denge egzersizleri'],
    warning: 'Düşme sonrası ayağa basamama veya ani şiddetli sırt ağrısı kırık belirtisi olabilir; hekime başvurun.',
    sources: [
      SourceRef('NIAMS — Osteoporosis', 'https://www.niams.nih.gov/health-topics/osteoporosis'),
      SourceRef('USPSTF — Osteoporosis to Prevent Fractures: Screening', 'https://www.uspreventiveservicestaskforce.org/uspstf/recommendation/osteoporosis-screening'),
    ],
  ),
  Disease(
    key: 'diyabet',
    title: 'Tip 2 diyabet',
    organ: 'Kan, pankreas ve damarlar',
    scene: 'organlar',
    icon: Icons.bloodtype_outlined,
    summary: 'Vücudun insüline yeterli yanıt verememesi (insülin direnci) ve zamanla pankreasın yeterli insülin üretememesiyle kan şekerinin yükselmesidir. Uzun süreli yüksek şeker göz, böbrek, sinir ve damarlarda hasara yol açar.',
    stages: [
      ('Normal', 'Açlık kan şekeri 100 mg/dL altında; insülin glikozu hücrelere sorunsuz taşır.'),
      ('Prediyabet', 'Açlık kan şekeri 100–125 mg/dL veya HbA1c %5,7–6,4. Yaşam tarzı değişikliğiyle diyabete geçiş önlenebilir veya geciktirilebilir.'),
      ('Diyabet', 'Açlık kan şekeri ≥126 mg/dL (tekrarlanan ölçümde) veya HbA1c ≥%6,5. Hücreler insüline direnç gösterir.'),
      ('Komplikasyonlar', 'Uzun süre kontrolsüz şeker küçük damarları (göz, böbrek, sinir) ve büyük damarları (kalp, beyin) etkiler.'),
    ],
    risks: ['Fazla kilo ve bel çevresi genişliği', 'Hareketsizlik', 'Ailede diyabet', 'Gebelik diyabeti öyküsü', '45 yaş üstü', 'Yüksek tansiyon ve kolesterol'],
    prevention: ['Kilo fazlası varsa %5–7 kilo kaybı', 'Haftada en az 150 dakika egzersiz', 'Şekerli içecekleri ve rafine karbonhidratları azaltmak', 'Risk varsa düzenli kan şekeri / HbA1c kontrolü'],
    treatment: ['Beslenme düzeni ve egzersiz tedavinin temelidir', 'Hekimin uygun gördüğü ağızdan ilaçlar veya insülin', 'Düzenli göz, böbrek ve ayak kontrolleri'],
    warning: 'Aşırı susama/idrara çıkma ile birlikte bilinç bulanıklığı, kusma veya meyve kokulu nefes acil durumdur: 112. Düşük şeker belirtileri (titreme, terleme, bilinç değişikliği) de acildir.',
    sources: [
      SourceRef('ADA — Diagnosis', 'https://diabetes.org/about-diabetes/diagnosis'),
      SourceRef('NIDDK — Type 2 Diabetes', 'https://www.niddk.nih.gov/health-information/diabetes/overview/what-is-diabetes/type-2-diabetes'),
      SourceRef('TEMD — Diabetes Mellitus Tanı, Tedavi ve İzlem Kılavuzu', 'https://temd.org.tr/kilavuzlar'),
    ],
  ),
];

class _PathologyScreenState extends State<PathologyScreen> with SingleTickerProviderStateMixin {
  late Disease _d = diseases.firstWhere((d) => d.key == widget.initial, orElse: () => diseases.first);
  double _prog = 0.5;
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  int get _stage => (_prog * (_d.stages.length - 1)).round();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _panel(String label, double p, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 6),
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AnimatedBuilder(animation: _anim, builder: (_, _) => CustomPaint(painter: TissuePainter(_d.key, p, _anim.value))),
          ),
        ),
      ]);

  Widget _list(String title, IconData icon, List<String> items, Color c) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, color: c), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w700))]),
          const SizedBox(height: 8),
          for (final s in items) Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(s))])),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final st = _d.stages[_stage];
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return ModuleScaffold(
      title: 'Hastalık ve Patoloji',
      subtitle: _d.title,
      icon: Icons.coronavirus_rounded,
      color: CategoryColors.education,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final d in diseases)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(d.icon, size: 18),
                  label: Text(d.title.split(' (').first),
                  selected: d.key == _d.key,
                  onSelected: (_) => setState(() {
                    _d = d;
                    _prog = 0.5;
                  }),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        Text(_d.summary),
        const SizedBox(height: 12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: _panel('Sağlıklı doku', 0, AppColors.success)),
              const SizedBox(width: 12),
              Expanded(child: _panel('Hastalıklı — ${st.$1}', _prog, _prog < 0.05 ? AppColors.success : AppColors.danger)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              const Text('İlerleme'),
              Expanded(child: Slider(value: _prog, divisions: 30, onChanged: (v) => setState(() => _prog = v))),
            ]),
            Row(children: [
              for (var i = 0; i < _d.stages.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _prog = i / (_d.stages.length - 1)),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: i == _stage ? AppColors.turquoise.withValues(alpha: 0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.turquoise.withValues(alpha: i == _stage ? 0.8 : 0.2)),
                      ),
                      child: Text(_d.stages[i].$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11), maxLines: 2),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: InfoBanner(st.$2, key: ValueKey('${_d.key}$_stage'), title: st.$1, kind: _stage == 0 ? BannerKind.success : _stage == _d.stages.length - 1 ? BannerKind.danger : BannerKind.warning),
            ),
            const SizedBox(height: 4),
            Text('Görseller şematiktir; gerçek mikroskobik görüntü değildir.', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(minItemWidth: 300, children: [
          _list('Risk faktörleri', Icons.warning_amber_rounded, _d.risks, AppColors.warning),
          _list('Korunma', Icons.shield_rounded, _d.prevention, AppColors.success),
          _list('Genel tedavi yaklaşımları', Icons.healing_rounded, _d.treatment, AppColors.info),
        ]),
        const SizedBox(height: 12),
        InfoBanner(_d.warning, kind: BannerKind.danger, title: 'Ne zaman acil?'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnatomyScreen(initial: _d.scene))),
            icon: const Icon(Icons.view_in_ar_rounded),
            label: Text('${_d.organ} — 3D modelde gör'),
          ),
          FilledButton.tonalIcon(
            onPressed: () => showAskAi(context, module: 'Patoloji', initial: '${_d.title} hakkında: ', hint: 'Ör. Bu hastalık nasıl anlaşılır? Hangi tetkikler yapılır?'),
            icon: const Icon(Icons.auto_awesome_rounded),
            label: const Text('Furkan AI\'ya sor'),
          ),
        ]),
        if (wide) const SizedBox(height: 8),
        const DisclaimerText(),
        SourceList(_d.sources),
      ]),
    );
  }
}

/// Şematik doku çizimleri. p: 0 = sağlıklı, 1 = en ileri evre. a: 0..1 animasyon fazı.
class TissuePainter extends CustomPainter {
  TissuePainter(this.kind, this.p, this.a);
  final String kind;
  final double p, a;

  @override
  void paint(Canvas c, Size s) {
    switch (kind) {
      case 'ateroskleroz':
        _artery(c, s);
      case 'amfizem':
        _alveoli(c, s);
      case 'yagli_karaciger':
        _liver(c, s);
      case 'osteoporoz':
        _bone(c, s);
      case 'diyabet':
        _glucose(c, s);
    }
  }

  /// Damar kesiti: plak lümeni daraltır, kan akışı yavaşlar.
  static double lumenFraction(double p) => 1 - 0.85 * math.pow(p, 1.3);

  void _artery(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFFEBEE));
    final ctr = s.center(Offset.zero), R = s.shortestSide * 0.42;
    c.drawCircle(ctr, R, Paint()..color = const Color(0xFFE57373)); // dış duvar
    c.drawCircle(ctr, R * 0.82, Paint()..color = const Color(0xFFFFCDD2)); // iç tabaka
    // plak: üst tarafta hilal
    final lf = lumenFraction(p);
    final lumenR = R * 0.74 * math.sqrt(lf);
    final lumenCtr = ctr + Offset(0, (R * 0.74 - lumenR) * 0.85);
    if (p > 0.02) {
      final plaque = Path()
        ..addOval(Rect.fromCircle(center: ctr, radius: R * 0.8))
        ..addOval(Rect.fromCircle(center: lumenCtr, radius: lumenR))
        ..fillType = PathFillType.evenOdd;
      c.drawPath(plaque, Paint()..color = const Color(0xFFFFE082));
      // lipit çekirdek
      c.drawOval(Rect.fromCenter(center: ctr - Offset(0, R * 0.45), width: R * 0.7 * p, height: R * 0.25 * p), Paint()..color = const Color(0xFFFFB300));
      if (p > 0.85) {
        // pıhtı
        c.drawCircle(lumenCtr - Offset(0, lumenR * 0.5), lumenR * 0.55, Paint()..color = const Color(0xFF8E0000).withValues(alpha: 0.9));
      }
    }
    c.drawCircle(lumenCtr, lumenR, Paint()..color = const Color(0xFFC62828)); // kan
    // akan kan hücreleri
    final rnd = math.Random(3);
    for (var i = 0; i < 18; i++) {
      final ang = rnd.nextDouble() * math.pi * 2;
      final rr = rnd.nextDouble() * lumenR * 0.8;
      final pulse = 1 + 0.15 * math.sin((a + i / 18) * math.pi * 2) * lf;
      c.drawCircle(lumenCtr + Offset(math.cos(ang) * rr, math.sin(ang) * rr) * pulse, 3, Paint()..color = const Color(0xFFFF8A80));
    }
    _tag(c, s, 'Lümen: %${(lf * 100).round()}');
  }

  void _alveoli(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFCE4EC));
    final rnd = math.Random(7);
    // ızgara üzerine alveoller; p arttıkça komşular birleşir
    const n = 7;
    final cell = s.width / n;
    final breathe = 1 + 0.04 * math.sin(a * math.pi * 2);
    final merged = <int>{};
    final walls = Paint()
      ..color = const Color(0xFFD81B60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * (1 - 0.5 * p);
    for (var i = 0; i < n * n; i++) {
      if (merged.contains(i)) continue;
      final x = i % n, y = i ~/ n;
      var r = cell * 0.44;
      var cx = (x + 0.5) * cell, cy = (y + 0.5) * cell;
      // birleşme olasılığı
      if (rnd.nextDouble() < p * 0.9 && x < n - 1) {
        merged.add(i + 1);
        cx += cell / 2;
        r = cell * 0.85;
        if (rnd.nextDouble() < p * 0.6 && y < n - 1) {
          merged
            ..add(i + n)
            ..add(i + n + 1);
          cy += cell / 2;
          r = cell * 1.15;
        }
      }
      final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r * breathe);
      c.drawOval(rect, Paint()..color = Colors.white.withValues(alpha: 0.9));
      c.drawOval(rect, walls);
      // kılcal damar noktaları
      if (p < 0.9) c.drawCircle(Offset(cx + r * 0.7, cy), 2.4 * (1 - p), Paint()..color = const Color(0xFFC62828));
    }
    _tag(c, s, 'Gaz değişim yüzeyi: ~%${(100 - 70 * p).round()}');
  }

  void _liver(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = Color.lerp(const Color(0xFF8D3B2E), const Color(0xFFC9A05B), p * 0.7)!);
    const n = 6;
    final cell = s.width / n;
    final rnd = math.Random(11);
    final border = Paint()
      ..color = const Color(0xFF5D1F16).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final r = Rect.fromLTWH(x * cell + 2, y * cell + 2, cell - 4, cell - 4);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = const Color(0xFFA0522D).withValues(alpha: 0.65));
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), border);
        // çekirdek (büyük yağ damlası çekirdeği kenara iter)
        final fat = (p * 1.4 - rnd.nextDouble() * 0.5).clamp(0.0, 1.0);
        final nucleus = r.center + Offset(fat * cell * 0.28, -fat * cell * 0.28);
        if (fat > 0) c.drawCircle(r.center, cell * 0.34 * fat, Paint()..color = const Color(0xFFFFF8E1));
        c.drawCircle(nucleus, cell * 0.08, Paint()..color = const Color(0xFF3E2723));
      }
    }
    // iltihap hücreleri
    if (p > 0.45) {
      for (var i = 0; i < (p * 14).round(); i++) {
        c.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height), 3.5, Paint()..color = const Color(0xFF1A237E).withValues(alpha: 0.8));
      }
    }
    // fibrozis: skar bantları
    if (p > 0.7) {
      final scar = Paint()
        ..color = Colors.white.withValues(alpha: (p - 0.7) * 2.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 + (p - 0.7) * 16;
      final path = Path()
        ..moveTo(0, s.height * 0.35)
        ..quadraticBezierTo(s.width * 0.5, s.height * 0.2, s.width, s.height * 0.45)
        ..moveTo(s.width * 0.3, 0)
        ..quadraticBezierTo(s.width * 0.4, s.height * 0.6, s.width * 0.25, s.height)
        ..moveTo(s.width * 0.7, s.height * 0.4)
        ..lineTo(s.width * 0.75, s.height);
      c.drawPath(path, scar);
    }
    _tag(c, s, 'Yağlı hücre oranı: ~%${(math.min(1.0, p * 1.4) * 100).round()}');
  }

  void _bone(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF3E2723));
    final rnd = math.Random(5);
    final nodes = <Offset>[for (var i = 0; i < 70; i++) Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height)];
    final keepRnd = math.Random(9);
    for (var i = 0; i < nodes.length; i++) {
      // en yakın 3 komşuya trabekül
      final d = [for (var j = 0; j < nodes.length; j++) if (j != i) (j, (nodes[i] - nodes[j]).distance)]..sort((x, y) => x.$2.compareTo(y.$2));
      for (final (j, dist) in d.take(3)) {
        if (j < i) continue;
        final lost = keepRnd.nextDouble() < p * 0.65;
        if (lost) continue;
        c.drawLine(nodes[i], nodes[j], Paint()
          ..color = const Color(0xFFFFF3E0)
          ..strokeWidth = math.max(1.0, (7 - dist / 18) * (1 - 0.65 * p))
          ..strokeCap = StrokeCap.round);
      }
    }
    final t = p < 0.33 ? -0.5 + p * -1.5 : p < 0.66 ? -1.0 - (p - 0.33) * 4.5 : -2.5 - (p - 0.66) * 3;
    _tag(c, s, 'Örnek T-skoru: ${t.toStringAsFixed(1).replaceAll('.', ',')}');
  }

  /// Açlık kan şekeri (mg/dL) — evre kaydırıcısına karşılık şematik değer.
  static int fastingGlucose(double p) => (85 + p * 115).round();

  void _glucose(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFFEBEE));
    // damar
    final vessel = Rect.fromLTWH(0, s.height * 0.28, s.width, s.height * 0.44);
    c.drawRect(vessel, Paint()..color = const Color(0xFFE53935).withValues(alpha: 0.85));
    // hücreler (alt) ve insülin reseptörleri
    for (var i = 0; i < 4; i++) {
      final cell = Rect.fromLTWH(i * s.width / 4 + 6, s.height * 0.76, s.width / 4 - 12, s.height * 0.2);
      c.drawRRect(RRect.fromRectAndRadius(cell, const Radius.circular(12)), Paint()..color = const Color(0xFF81C784));
      // reseptör: direnç arttıkça soluk
      c.drawRect(Rect.fromCenter(center: Offset(cell.center.dx, cell.top), width: 10, height: 10), Paint()..color = Color.lerp(const Color(0xFF1B5E20), Colors.grey, p)!);
    }
    final rnd = math.Random(13);
    final glucose = (8 + p * 34).round();
    for (var i = 0; i < glucose; i++) {
      final x = (rnd.nextDouble() * s.width + a * s.width * 0.6) % s.width;
      final y = vessel.top + 10 + rnd.nextDouble() * (vessel.height - 20);
      _hex(c, Offset(x, y), 6, const Color(0xFFFFEB3B));
    }
    // hücreye giren glikoz (sağlıklıda çok, dirençte az)
    final entering = ((1 - p) * 4).round();
    for (var i = 0; i < entering; i++) {
      final cx = i * s.width / 4 + s.width / 8;
      final y = vessel.bottom + ((a + i * 0.25) % 1.0) * s.height * 0.06;
      _hex(c, Offset(cx, y), 5, const Color(0xFFFFEB3B));
    }
    // insülin (anahtar)
    for (var i = 0; i < 5; i++) {
      final x = (i * s.width / 5 + a * s.width) % s.width;
      c.drawCircle(Offset(x, vessel.top + 14), 4, Paint()..color = const Color(0xFF1565C0));
    }
    _tag(c, s, 'Açlık kan şekeri: ${fastingGlucose(p)} mg/dL');
  }

  void _hex(Canvas c, Offset o, double r, Color col) {
    final path = Path();
    for (var k = 0; k < 6; k++) {
      final ang = k * math.pi / 3;
      final pt = o + Offset(math.cos(ang), math.sin(ang)) * r;
      k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = col);
    c.drawPath(path, Paint()
      ..color = Colors.black26
      ..style = PaintingStyle.stroke);
  }

  void _tag(Canvas c, Size s, String text) {
    final tp = TextPainter(text: TextSpan(text: text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, fontFamily: 'Inter')), textDirection: TextDirection.ltr)..layout();
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(6, s.height - tp.height - 12, tp.width + 12, tp.height + 6), const Radius.circular(8));
    c.drawRRect(r, Paint()..color = Colors.black.withValues(alpha: 0.55));
    tp.paint(c, Offset(12, s.height - tp.height - 9));
  }

  @override
  bool shouldRepaint(covariant TissuePainter o) => o.p != p || o.a != a || o.kind != kind;
}
