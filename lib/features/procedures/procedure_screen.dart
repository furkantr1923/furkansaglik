import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/narration.dart';
import '../../core/widgets/ui.dart';

/// Tıbbi işlem simülatörü: yaygın işlemlerin adım adım, sesli ve animasyonlu eğitim anlatımı.
/// Gerçek cerrahi görüntü değildir; tıbbi karar veya hazırlık talimatı yerine geçmez.
class ProcedureScreen extends StatefulWidget {
  const ProcedureScreen({super.key, this.initial = 'stent'});
  final String initial;
  @override
  State<ProcedureScreen> createState() => _ProcedureScreenState();
}

class Procedure {
  const Procedure({required this.key, required this.title, required this.icon, required this.duration, required this.anesthesia, required this.steps, required this.before, required this.after, required this.ask, required this.sources});
  final String key, title, duration, anesthesia;
  final IconData icon;
  final List<(String, String)> steps; // (başlık, anlatım)
  final List<String> before, after, ask;
  final List<SourceRef> sources;
}

const procedures = <Procedure>[
  Procedure(
    key: 'stent',
    title: 'Koroner anjiyografi ve stent',
    icon: Icons.favorite_rounded,
    duration: 'Genellikle 30–90 dakika',
    anesthesia: 'Lokal anestezi + hafif sakinleştirici; hasta uyanıktır',
    steps: [
      ('Giriş yeri', 'İşlem genellikle bilekteki radyal arterden veya kasıktaki femoral arterden yapılır. Bölge uyuşturulur ve damara ince bir kılıf yerleştirilir.'),
      ('Kateterin ilerletilmesi', 'Esnek, ince bir boru olan kateter, röntgen görüntüsü eşliğinde damar içinden kalbe kadar ilerletilir. Damarların içinde sinir uçları olmadığından bu ilerleme genellikle hissedilmez.'),
      ('Kontrast madde', 'Koroner arterlere kontrast madde verilir ve röntgen filmleri çekilir. Böylece damar içindeki daralmalar görünür hale gelir. Bu sırada kısa süreli sıcaklık hissi olabilir.'),
      ('Balon ile genişletme', 'Ciddi bir darlık varsa ince bir kılavuz tel darlığın ötesine geçirilir. Tel üzerinden ilerletilen balon şişirilerek plak damar duvarına doğru itilir.'),
      ('Stent yerleştirme', 'Balonun üzerindeki metal örgü tüp, yani stent, balon şişirildiğinde açılır ve damar duvarına yerleşir. Balon söndürülüp çıkarılır, stent kalıcı olarak yerinde kalır.'),
      ('Sonuç ve iyileşme', 'Kan akışı yeniden sağlanmıştır. Kateter çıkarılır ve giriş yerine baskı uygulanır. Hekimin önerdiği pıhtı önleyici ilaçların düzenli kullanımı stentin açık kalması için çok önemlidir.'),
    ],
    before: ['Aç kalma süresi ve kullanılan ilaçlar (özellikle kan sulandırıcılar, metformin) hekim tarafından belirlenir', 'Kontrast madde veya iyot alerjisi ve böbrek hastalığı mutlaka bildirilmelidir'],
    after: ['Giriş yerinde kanama, şişlik veya morarma takip edilir', 'Göğüs ağrısı, nefes darlığı veya giriş yerinde hızla büyüyen şişlik acil durumdur — 112'],
    ask: ['Darlık ilaçla mı, stentle mi, bypass ile mi tedavi edilmeli?', 'Pıhtı önleyici ilaçları ne kadar süre kullanmalıyım?', 'Ne zaman egzersize ve işe dönebilirim?'],
    sources: [
      SourceRef('NHLBI — Coronary Angioplasty and Stent Placement', 'https://www.nhlbi.nih.gov/health/stents'),
      SourceRef('MedlinePlus — Angioplasty and stent placement - heart', 'https://medlineplus.gov/ency/article/007473.htm'),
    ],
  ),
  Procedure(
    key: 'apendektomi',
    title: 'Laparoskopik apandisit ameliyatı',
    icon: Icons.healing_rounded,
    duration: 'Genellikle 30–60 dakika',
    anesthesia: 'Genel anestezi',
    steps: [
      ('Anestezi', 'Hasta genel anestezi ile uyutulur. Anestezi uzmanı solunum, nabız ve tansiyonu işlem boyunca sürekli izler.'),
      ('Karnın şişirilmesi', 'Göbek çevresinden açılan küçük bir kesiden karın içine karbondioksit gazı verilir. Böylece organlar arasında çalışma alanı oluşur.'),
      ('Kamera ve aletler', 'Genellikle üç küçük kesiden ince borular (trokarlar) yerleştirilir. Birinden kamera, diğerlerinden ince cerrahi aletler girilir; cerrah ekrandan izler.'),
      ('Apandisin bulunması', 'Kalın bağırsağın başlangıcındaki, parmak biçimli apandis bulunur. Besleyen damarı mühürlenir veya bağlanır.'),
      ('Çıkarma', 'Apandisin tabanı zımba veya düğümlerle kapatılır, apandis kesilir ve bir torba içinde küçük kesilerden birinden dışarı alınır.'),
      ('Kapatma', 'Gaz boşaltılır, aletler çıkarılır ve küçük kesiler dikilir. Açık ameliyata göre ağrı genellikle daha az, iyileşme daha hızlıdır.'),
    ],
    before: ['Ameliyat öncesi aç kalma süresi anestezi ekibince belirlenir', 'Kullanılan ilaçlar ve alerjiler bildirilmelidir'],
    after: ['Omuz ağrısı, karına verilen gaza bağlı geçici olabilir', 'Ateş, artan karın ağrısı, yara yerinde kızarıklık/akıntı olursa hekime başvurulmalıdır'],
    ask: ['Ameliyat laparoskopik mi yapılacak, açık ameliyata geçme olasılığı var mı?', 'Hastanede kaç gün kalacağım?', 'Ağır kaldırmaya ne zaman başlayabilirim?'],
    sources: [
      SourceRef('MedlinePlus — Appendectomy', 'https://medlineplus.gov/ency/article/002921.htm'),
      SourceRef('NIDDK — Appendicitis', 'https://www.niddk.nih.gov/health-information/digestive-diseases/appendicitis'),
    ],
  ),
  Procedure(
    key: 'katarakt',
    title: 'Katarakt ameliyatı (fakoemülsifikasyon)',
    icon: Icons.remove_red_eye_rounded,
    duration: 'Genellikle 15–30 dakika',
    anesthesia: 'Damla veya lokal anestezi; hasta uyanıktır',
    steps: [
      ('Hazırlık', 'Göz bebeği damlalarla büyütülür, göz uyuşturulur ve göz çevresi temizlenir. Hasta uyanıktır ancak ağrı hissetmez.'),
      ('Küçük kesi', 'Saydam tabakanın, yani korneanın kenarından birkaç milimetrelik çok küçük bir kesi yapılır.'),
      ('Kapsülün açılması', 'Bulanıklaşmış doğal merceği saran ince zarın ön yüzünde dairesel bir pencere açılır.'),
      ('Merceğin parçalanması', 'Ultrason enerjisi veren ince bir uçla bulanık mercek küçük parçalara ayrılır ve aynı anda emilerek çıkarılır.'),
      ('Yapay mercek', 'Katlanabilir yapay göz içi mercek, aynı küçük kesiden yerleştirilir ve kapsülün içinde kendiliğinden açılır.'),
      ('Sonuç', 'Kesi genellikle dikiş gerektirmeden kendiliğinden kapanır. Görme birkaç gün içinde belirgin şekilde düzelir; hekimin verdiği damlalar düzenli kullanılır.'),
    ],
    before: ['Göz ölçümleri ile uygun yapay mercek gücü hesaplanır', 'Kullanılan ilaçlar (özellikle prostat ilaçları ve kan sulandırıcılar) bildirilmelidir'],
    after: ['Gözü ovuşturmaktan kaçınılmalı, koruyucu kapak önerildiği gibi kullanılmalıdır', 'Ani görme kaybı, artan ağrı veya kızarıklık acil göz muayenesi gerektirir'],
    ask: ['Hangi tip yapay mercek benim için uygun?', 'Ameliyattan sonra gözlüğe ihtiyacım olacak mı?', 'Araç kullanmaya ne zaman başlayabilirim?'],
    sources: [
      SourceRef('National Eye Institute — Cataracts', 'https://www.nei.nih.gov/learn-about-eye-health/eye-conditions-and-diseases/cataracts'),
      SourceRef('American Academy of Ophthalmology — Cataract Surgery', 'https://www.aao.org/eye-health/diseases/what-is-cataract-surgery'),
    ],
  ),
  Procedure(
    key: 'kolonoskopi',
    title: 'Kolonoskopi',
    icon: Icons.search_rounded,
    duration: 'Genellikle 20–60 dakika',
    anesthesia: 'Genellikle sedasyon (uyku hali)',
    steps: [
      ('Bağırsak temizliği', 'İşlemden önceki gün özel bir diyet ve hekimin verdiği bağırsak temizleme solüsyonu kullanılır. Temiz bir bağırsak, küçük poliplerin bile görülebilmesi için şarttır.'),
      ('Sedasyon', 'Hasta sol yanına yatırılır ve damar yolundan sakinleştirici ilaç verilir. Çoğu kişi işlemi hatırlamaz.'),
      ('Kolonoskopun ilerletilmesi', 'Ucunda ışık ve kamera bulunan esnek bir tüp, kolonoskop, makattan girilerek kalın bağırsak boyunca ilerletilir. Görüşü açmak için bağırsağa hava veya karbondioksit verilir.'),
      ('İnceleme', 'Kolonoskop kalın bağırsağın başlangıcına kadar ulaştıktan sonra yavaşça geri çekilirken bağırsak duvarı dikkatle incelenir.'),
      ('Polip alınması', 'Polip görülürse genellikle aynı işlemde, tel bir halka veya küçük bir pens ile çıkarılır ve patolojik incelemeye gönderilir. Bu, kanser gelişimini önleyebilir.'),
      ('Bitiş', 'İşlem sonrası şişkinlik ve gaz olabilir. Sedasyon nedeniyle o gün araç kullanılmaz; bir refakatçi gereklidir.'),
    ],
    before: ['Bağırsak temizleme talimatına eksiksiz uyulmalıdır', 'Kan sulandırıcı, demir ve diyabet ilaçlarının nasıl kullanılacağı hekime sorulmalıdır'],
    after: ['Şiddetli karın ağrısı, ateş veya fazla miktarda kanama olursa hemen başvurulmalıdır', 'Patoloji sonucuna göre bir sonraki kontrol zamanı belirlenir'],
    ask: ['Polip alındı mı, patoloji sonucu ne zaman çıkar?', 'Bir sonraki kolonoskopim ne zaman olmalı?', 'Ailemdekiler için tarama önerisi var mı?'],
    sources: [
      SourceRef('NIDDK — Colonoscopy', 'https://www.niddk.nih.gov/health-information/diagnostic-tests/colonoscopy'),
      SourceRef('T.C. Sağlık Bakanlığı — Kanser Taramaları', 'https://www.saglik.gov.tr/TR-102171/erken-teshis-hayat-kurtarir.html'),
    ],
  ),
  Procedure(
    key: 'mr',
    title: 'MR (manyetik rezonans) çekimi',
    icon: Icons.blur_circular_rounded,
    duration: 'Genellikle 15–60 dakika',
    anesthesia: 'Gerekmez (kapalı alan korkusunda sakinleştirici düşünülebilir)',
    steps: [
      ('Güvenlik kontrolü', 'MR güçlü bir mıknatıs kullanır, radyasyon içermez. Kalp pili, metal implantlar, metal parçacık öyküsü ve gebelik mutlaka sorulur; tüm metal eşyalar çıkarılır.'),
      ('Yerleşme', 'Hasta hareketli masaya yatırılır. İncelenecek bölgenin üzerine sinyal alan bobinler yerleştirilir, kulak koruyucu verilir.'),
      ('Tünele giriş', 'Masa yavaşça cihazın tüneline kayar. Hastanın elinde, gerektiğinde teknisyene haber vermesi için bir çağrı butonu bulunur.'),
      ('Çekim', 'Cihaz, manyetik alan ve radyo dalgalarıyla vücuttaki hidrojen atomlarından sinyal toplar. Bu sırada yüksek, ritmik sesler duyulur; görüntünün net olması için kıpırdamamak çok önemlidir.'),
      ('Kontrast (gerekirse)', 'Bazı incelemelerde damar yolundan gadolinyum içeren kontrast madde verilir. Böbrek hastalığı olanlarda önceden değerlendirme yapılır.'),
      ('Bitiş', 'Masa tünelden çıkar. Kontrast verilmediyse günlük hayata hemen dönülebilir. Görüntüleri radyolog değerlendirir ve rapor hazırlar.'),
    ],
    before: ['Metal implant, kalp pili, insülin pompası veya gebelik varsa mutlaka bildirin', 'Kapalı alan korkusu varsa önceden söyleyin'],
    after: ['Kontrast sonrası bol su içmek genellikle önerilir', 'Döküntü, nefes darlığı gibi alerji belirtileri hemen bildirilmelidir'],
    ask: ['Kontrastlı mı kontrastsız mı çekilecek?', 'Raporu ne zaman alabilirim, kim değerlendirecek?', 'Önceki görüntülerimle karşılaştırılacak mı?'],
    sources: [
      SourceRef('NIBIB — Magnetic Resonance Imaging (MRI)', 'https://www.nibib.nih.gov/science-education/science-topics/magnetic-resonance-imaging-mri'),
      SourceRef('MedlinePlus — MRI', 'https://medlineplus.gov/mriscans.html'),
    ],
  ),
];

class _ProcedureScreenState extends State<ProcedureScreen> with SingleTickerProviderStateMixin {
  late Procedure _p = procedures.firstWhere((p) => p.key == widget.initial, orElse: () => procedures.first);
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  late NarrationController _narr = _make();

  NarrationController _make() => NarrationController([for (final s in _p.steps) '${s.$1}. ${s.$2}'], onStep: (_) {
        if (mounted) setState(() {});
        _anim.forward(from: 0);
        _anim.repeat();
      });

  void _select(Procedure p) {
    _narr.pause();
    _narr.dispose();
    setState(() {
      _p = p;
      _narr = _make();
    });
  }

  @override
  void dispose() {
    _narr.dispose();
    _anim.dispose();
    super.dispose();
  }

  Widget _list(String title, IconData icon, List<String> items, Color c) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, color: c), const SizedBox(width: 8), Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)))]),
          const SizedBox(height: 8),
          for (final s in items) Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(s))])),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final step = _narr.index;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final stage = AppCard(
      padding: const EdgeInsets.all(10),
      color: const Color(0xFF0E1B2E),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: AppColors.turquoise, borderRadius: BorderRadius.circular(20)),
            child: Text('Adım ${step + 1}/${_p.steps.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(_p.steps[step].$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
        ]),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 16 / 10,
          child: AnimatedBuilder(animation: _anim, builder: (_, _) => CustomPaint(painter: ProcedurePainter(_p.key, step, _anim.value))),
        ),
        const SizedBox(height: 8),
        NarrationBar(controller: _narr, dark: true),
      ]),
    );
    final info = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.schedule_rounded, size: 18), const SizedBox(width: 6), Expanded(child: Text(_p.duration))]),
          const SizedBox(height: 6),
          Row(children: [const Icon(Icons.bedtime_rounded, size: 18), const SizedBox(width: 6), Expanded(child: Text(_p.anesthesia))]),
        ]),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < _p.steps.length; i++)
        ListTile(
          dense: true,
          selected: i == step,
          selectedTileColor: AppColors.turquoise.withValues(alpha: 0.1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: CircleAvatar(radius: 13, backgroundColor: i <= step ? AppColors.turquoise : Colors.grey.shade400, child: Text('${i + 1}', style: const TextStyle(fontSize: 12, color: Colors.white))),
          title: Text(_p.steps[i].$1),
          onTap: () => _narr.goTo(i),
        ),
    ]);
    return ModuleScaffold(
      title: 'Tıbbi İşlem Simülatörü',
      subtitle: _p.title,
      icon: Icons.healing_rounded,
      color: CategoryColors.education,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final p in procedures)
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(avatar: Icon(p.icon, size: 18), label: Text(p.title), selected: p.key == _p.key, onSelected: (_) => _select(p))),
          ]),
        ),
        const SizedBox(height: 10),
        const InfoBanner('Eğitim amaçlı şematik anlatımdır; gerçek cerrahi görüntü değildir. İşlem öncesi hazırlık ve ilaç kararları için mutlaka kendi hekiminizin talimatlarına uyun.', kind: BannerKind.warning),
        const SizedBox(height: 10),
        if (wide) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 7, child: stage), const SizedBox(width: 14), Expanded(flex: 4, child: info)]) else ...[stage, const SizedBox(height: 10), info],
        const SizedBox(height: 12),
        ResponsiveGrid(minItemWidth: 300, children: [
          _list('İşlem öncesi', Icons.checklist_rounded, _p.before, AppColors.info),
          _list('İşlem sonrası', Icons.local_hospital_rounded, _p.after, AppColors.warning),
          _list('Doktorunuza sorabilecekleriniz', Icons.question_answer_rounded, _p.ask, AppColors.turquoise),
        ]),
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
          onPressed: () => showAskAi(context, module: 'Tıbbi işlemler', initial: '${_p.title} hakkında: ', hint: 'Ör. Bu işlemden sonra nelere dikkat etmeliyim?'),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Bu işlemle ilgili Furkan AI\'ya sor'),
        ),
        const SizedBox(height: 8),
        SourceList(_p.sources),
      ]),
    );
  }
}

/// İşlem animasyonları (şematik). step: adım, t: 0..1 adım içi animasyon.
class ProcedurePainter extends CustomPainter {
  ProcedurePainter(this.key, this.step, this.t);
  final String key;
  final int step;
  final double t;

  static const bg = Color(0xFF0E1B2E);
  double get e => Curves.easeInOut.transform(t);

  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)), Paint()..color = const Color(0xFF13263F));
    switch (key) {
      case 'stent':
        _stent(c, s);
      case 'apendektomi':
        _lap(c, s);
      case 'katarakt':
        _eye(c, s);
      case 'kolonoskopi':
        _colon(c, s);
      case 'mr':
        _mri(c, s);
    }
  }

  void _text(Canvas c, String txt, Offset o, {Color color = Colors.white70, double size = 12, bool center = false}) {
    final tp = TextPainter(text: TextSpan(text: txt, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w600, fontFamily: 'Inter')), textDirection: TextDirection.ltr)..layout(maxWidth: 260);
    tp.paint(c, center ? o - Offset(tp.width / 2, 0) : o);
  }

  // ---------- Stent ----------
  void _stent(Canvas c, Size s) {
    if (step <= 1) {
      // vücut silueti ve kateter yolu
      final body = Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      final cx = s.width * 0.5;
      c.drawCircle(Offset(cx, s.height * 0.14), s.height * 0.08, body);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, s.height * 0.48), width: s.width * 0.22, height: s.height * 0.52), const Radius.circular(30)), body);
      final arm = Path()
        ..moveTo(cx + s.width * 0.11, s.height * 0.28)
        ..quadraticBezierTo(cx + s.width * 0.25, s.height * 0.45, cx + s.width * 0.3, s.height * 0.68);
      c.drawPath(arm, body..strokeWidth = 14);
      c.drawCircle(Offset(cx - s.width * 0.02, s.height * 0.36), 16, Paint()..color = const Color(0xFFE53935).withValues(alpha: 0.6)); // kalp
      final cath = Path()
        ..moveTo(cx + s.width * 0.3, s.height * 0.68)
        ..quadraticBezierTo(cx + s.width * 0.25, s.height * 0.45, cx + s.width * 0.11, s.height * 0.28)
        ..quadraticBezierTo(cx + s.width * 0.02, s.height * 0.26, cx - s.width * 0.02, s.height * 0.36);
      final m = cath.computeMetrics().first;
      final frac = step == 0 ? 0.08 : e;
      c.drawPath(m.extractPath(0, m.length * frac), Paint()
        ..color = const Color(0xFF4FC3F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);
      final tip = m.getTangentForOffset(m.length * frac)!.position;
      c.drawCircle(tip, 5, Paint()..color = const Color(0xFF4FC3F7));
      _text(c, step == 0 ? 'Bilek (radyal arter) girişi' : 'Kateter kalbe ilerliyor', Offset(s.width / 2, s.height - 24), center: true);
      return;
    }
    // damar boyuna kesit
    final top = s.height * 0.3, bot = s.height * 0.7, mid = (top + bot) / 2;
    final wall = Paint()..color = const Color(0xFFE57373);
    c.drawRect(Rect.fromLTRB(0, top - 14, s.width, top), wall);
    c.drawRect(Rect.fromLTRB(0, bot, s.width, bot + 14), wall);
    final px = s.width * 0.5;
    var plaqueH = (bot - top) * 0.36;
    if (step == 3) plaqueH *= 1 - 0.65 * e;
    if (step >= 4) plaqueH *= 0.35;
    final plaque = Paint()..color = const Color(0xFFFFE082);
    c.drawOval(Rect.fromCenter(center: Offset(px, top + plaqueH / 2), width: s.width * 0.26, height: plaqueH * 1.2), plaque);
    c.drawOval(Rect.fromCenter(center: Offset(px, bot - plaqueH / 2), width: s.width * 0.26, height: plaqueH * 1.2), plaque);
    // kan/kontrast akışı
    final flow = step == 2 ? const Color(0xFF90CAF9) : const Color(0xFFC62828);
    final speedFactor = step >= 4 ? 1.0 : 0.4;
    for (var i = 0; i < 16; i++) {
      final x = ((i / 16 + t * speedFactor) % 1.0) * s.width;
      final narrow = (x - px).abs() < s.width * 0.13;
      final yy = mid + math.sin(i * 1.7) * (narrow ? (bot - top) / 2 - plaqueH - 4 : (bot - top) * 0.35);
      c.drawCircle(Offset(x, yy), 4, Paint()..color = flow.withValues(alpha: step == 2 ? (x / s.width < e ? 1 : 0.1) : 0.9));
    }
    if (step >= 3) {
      c.drawLine(Offset(0, mid), Offset(s.width, mid), Paint()
        ..color = Colors.white70
        ..strokeWidth = 1.5);
      final bw = s.width * 0.3;
      final bh = step == 3 ? 10 + ((bot - top) - 2 * plaqueH - 10) * e : (bot - top) - 2 * plaqueH - 4;
      if (step == 3 || (step == 4 && t < 0.5)) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(px, mid), width: bw, height: bh), const Radius.circular(12)), Paint()..color = const Color(0xFF4FC3F7).withValues(alpha: 0.55));
      }
      if (step >= 4) {
        final sh = (bot - top) - 2 * plaqueH - 2;
        final mesh = Paint()
          ..color = const Color(0xFFCFD8DC)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke;
        final r = Rect.fromCenter(center: Offset(px, mid), width: bw, height: sh);
        for (var k = 0; k <= 10; k++) {
          final x = r.left + k * r.width / 10;
          c.drawLine(Offset(x, r.top), Offset(x + r.width / 10, r.bottom), mesh);
          c.drawLine(Offset(x + r.width / 10, r.top), Offset(x, r.bottom), mesh);
        }
      }
    }
    _text(c, ['', '', 'Kontrast: darlık görünür', 'Balon şişiriliyor', 'Stent açıldı', 'Akış yeniden sağlandı'][step], Offset(s.width / 2, s.height - 24), center: true);
  }

  // ---------- Laparoskopi ----------
  void _lap(Canvas c, Size s) {
    final ctr = Offset(s.width / 2, s.height * 0.55);
    final inflate = step == 0 ? 0.0 : step == 1 ? e : step == 5 ? 1 - e : 1.0;
    final belly = Rect.fromCenter(center: ctr, width: s.width * 0.62, height: s.height * (0.5 + 0.12 * inflate));
    c.drawOval(belly, Paint()..color = const Color(0xFFFFCCBC).withValues(alpha: 0.85));
    if (step == 0) {
      for (var k = 0; k < 3; k++) {
        c.drawCircle(Offset(s.width * 0.2 + k * 30, s.height * 0.2 + math.sin(t * 6 + k) * 6), 6, Paint()..color = Colors.lightBlueAccent.withValues(alpha: 0.6));
      }
      _text(c, 'Genel anestezi — hayati bulgular izleniyor', Offset(s.width / 2, s.height - 24), center: true);
      _ecgLine(c, Rect.fromLTWH(s.width * 0.6, s.height * 0.1, s.width * 0.34, 40));
      return;
    }
    final ports = [Offset(ctr.dx, belly.top + belly.height * 0.42), Offset(belly.left + belly.width * 0.2, belly.top + belly.height * 0.7), Offset(belly.left + belly.width * 0.55, belly.bottom - belly.height * 0.12)];
    if (step == 1) {
      for (var k = 0; k < 10; k++) {
        final a = k / 10 * math.pi * 2 + t * 4;
        c.drawCircle(ports[0] + Offset(math.cos(a), math.sin(a)) * (20 + 60 * e), 3, Paint()..color = Colors.white54);
      }
      _text(c, 'CO₂ ile karın şişiriliyor', Offset(s.width / 2, s.height - 24), center: true);
    }
    if (step >= 2 && step < 5) {
      for (final p in ports) {
        c.drawCircle(p, 7, Paint()..color = Colors.white);
      }
      final tools = Paint()
        ..color = const Color(0xFFB0BEC5)
        ..strokeWidth = 4;
      c.drawLine(ports[0], ports[0] - const Offset(0, 50), tools);
      c.drawLine(ports[1], ports[1] - const Offset(40, 40), tools);
      c.drawLine(ports[2], ports[2] + const Offset(40, -50), tools);
    }
    // apandis (sağ alt kadran: izleyiciye göre sol)
    final app = Offset(belly.left + belly.width * 0.28, belly.top + belly.height * 0.72);
    if (step >= 2) {
      c.drawCircle(app + const Offset(30, -10), 22, Paint()..color = const Color(0xFFF48FB1)); // çekum
      if (!(step == 4 && t > 0.6) && step < 5) {
        final appPaint = Paint()
          ..color = step >= 3 ? const Color(0xFFE53935) : const Color(0xFFF06292)
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round;
        final lift = step == 4 ? e * 30 : 0.0;
        c.drawLine(app + const Offset(14, 4), app + Offset(-14, 30 - lift), appPaint);
      }
      if (step == 3) {
        c.drawCircle(app + const Offset(14, 4), 14 + 4 * math.sin(t * 6), Paint()
        ..color = Colors.yellowAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      }
    }
    if (step == 5) {
      for (final p in ports) {
        final st = Paint()
          ..color = Colors.black87
          ..strokeWidth = 1.5;
        c.drawLine(p - const Offset(6, 0), p + const Offset(6, 0), st);
        for (var k = -1; k <= 1; k++) {
          c.drawLine(p + Offset(k * 3.0, -3), p + Offset(k * 3.0, 3), st);
        }
      }
    }
    _text(c, ['', '', 'Kamera ve 3 ince alet yerleştirildi', 'Apandis bulundu', 'Apandis kesilip torbayla alınıyor', 'Küçük kesiler kapatıldı'][step], Offset(s.width / 2, 10), center: true);
  }

  void _ecgLine(Canvas c, Rect r) {
    final p = Path();
    for (var i = 0; i <= r.width; i++) {
      final x = i / r.width;
      final ph = (x * 2 + t * 2) % 1.0;
      final y = ph > 0.45 && ph < 0.5 ? -1.0 : ph > 0.5 && ph < 0.53 ? 0.4 : 0.0;
      i == 0 ? p.moveTo(r.left, r.center.dy) : p.lineTo(r.left + i, r.center.dy + y * r.height / 2);
    }
    c.drawPath(p, Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  // ---------- Katarakt ----------
  void _eye(Canvas c, Size s) {
    final ctr = Offset(s.width * 0.5, s.height * 0.5), R = s.height * 0.4;
    c.drawCircle(ctr, R, Paint()..color = Colors.white.withValues(alpha: 0.92)); // sklera
    final irisR = R * (step == 0 ? 0.55 - 0.1 * e : 0.45);
    c.drawCircle(ctr, R * 0.62, Paint()..color = const Color(0xFF6D4C41)); // iris
    c.drawCircle(ctr, irisR, Paint()..color = Colors.black); // göz bebeği
    // mercek: bulanıklık
    final cloudy = step < 3 ? 0.85 : step == 3 ? 0.85 * (1 - e) : 0.0;
    if (step <= 3) {
      final rnd = math.Random(4);
      final frag = step == 3 ? e : 0.0;
      for (var k = 0; k < 24; k++) {
        final a = rnd.nextDouble() * math.pi * 2, rr = rnd.nextDouble() * irisR * 0.8;
        final o = ctr + Offset(math.cos(a), math.sin(a)) * rr * (1 - frag * 0.7);
        c.drawCircle(o, irisR * 0.28 * (1 - frag * 0.6), Paint()..color = const Color(0xFFE0E0E0).withValues(alpha: cloudy * 0.45));
      }
    }
    // kesi
    if (step >= 1) {
      final cut = Paint()
        ..color = const Color(0xFF4FC3F7)
        ..strokeWidth = 3;
      final a0 = -0.35;
      final len = step == 1 ? e : 1.0;
      c.drawArc(Rect.fromCircle(center: ctr, radius: R * 0.66), a0, 0.3 * len, false, cut..style = PaintingStyle.stroke);
    }
    // kapsül penceresi
    if (step == 2) {
      c.drawArc(Rect.fromCircle(center: ctr, radius: irisR * 0.75), 0, math.pi * 2 * e, false, Paint()
        ..color = Colors.yellowAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
    }
    // alet
    if (step >= 2 && step <= 4) {
      final tipIn = ctr + Offset(irisR * 0.3 * math.cos(t * 6), irisR * 0.2 * math.sin(t * 6));
      final from = ctr + Offset(math.cos(-0.2) * R * 1.3, math.sin(-0.2) * R * 1.3);
      c.drawLine(from, tipIn, Paint()
        ..color = const Color(0xFFB0BEC5)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round);
      if (step == 3) {
        for (var k = 0; k < 3; k++) {
          c.drawCircle(tipIn, 8.0 + k * 8 + t * 8, Paint()
            ..color = Colors.lightBlueAccent.withValues(alpha: 0.4 - k * 0.12)
            ..style = PaintingStyle.stroke);
        }
      }
    }
    // yapay mercek
    if (step >= 4) {
      final open = step == 4 ? e : 1.0;
      final lens = Rect.fromCenter(center: ctr, width: irisR * 1.4 * (0.3 + 0.7 * open), height: irisR * 1.4);
      c.drawOval(lens, Paint()
        ..color = const Color(0xFF80DEEA).withValues(alpha: 0.45)
        ..style = PaintingStyle.fill);
      c.drawOval(lens, Paint()
        ..color = const Color(0xFF00BCD4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      // haptikler
      final hp = Paint()
        ..color = const Color(0xFF00BCD4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      c.drawArc(Rect.fromCenter(center: lens.topCenter, width: lens.width * 1.6 * open, height: 30), math.pi, math.pi * 0.6, false, hp);
      c.drawArc(Rect.fromCenter(center: lens.bottomCenter, width: lens.width * 1.6 * open, height: 30), 0, math.pi * 0.6, false, hp);
    }
    if (step == 5) {
      for (var k = 0; k < 6; k++) {
        final a = k / 6 * math.pi * 2 + t;
        c.drawLine(ctr + Offset(math.cos(a), math.sin(a)) * R * 1.05, ctr + Offset(math.cos(a), math.sin(a)) * R * 1.18, Paint()
          ..color = Colors.amberAccent
          ..strokeWidth = 2);
      }
    }
    _text(c, ['Göz bebeği büyütülüyor', 'Kornea kenarından küçük kesi', 'Kapsülde dairesel pencere', 'Ultrasonla bulanık mercek parçalanıyor', 'Katlanır yapay mercek açılıyor', 'Net görüş'][step], Offset(s.width / 2, s.height - 24), center: true);
  }

  // ---------- Kolonoskopi ----------
  void _colon(Canvas c, Size s) {
    final m = s.width * 0.14;
    final colon = Path()
      ..moveTo(s.width * 0.55, s.height * 0.92) // rektum
      ..lineTo(s.width * 0.55, s.height * 0.8)
      ..quadraticBezierTo(s.width * 0.75, s.height * 0.78, s.width - m, s.height * 0.7) // sigmoid
      ..lineTo(s.width - m, s.height * 0.18) // inen kolon
      ..lineTo(m, s.height * 0.18) // transvers
      ..lineTo(m, s.height * 0.75); // çıkan kolon → çekum
    c.drawPath(colon, Paint()
      ..color = const Color(0xFFF48FB1).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round);
    final metric = colon.computeMetrics().first;
    if (step == 0) {
      final rnd = math.Random(2);
      for (var k = 0; k < 20; k++) {
        final f = (rnd.nextDouble() + t * 0.6) % 1.0;
        final pos = metric.getTangentForOffset(metric.length * (1 - f))?.position;
        if (pos != null) c.drawCircle(pos, 4 * (1 - t * 0.5), Paint()..color = const Color(0xFF8D6E63).withValues(alpha: 0.8 * (1 - t)));
      }
      _text(c, 'Bağırsak temizliği', Offset(s.width / 2, s.height * 0.42), center: true);
      return;
    }
    if (step == 1) {
      _text(c, 'Sedasyon — hasta sol yanına yatırılır', Offset(s.width / 2, s.height * 0.42), center: true);
      return;
    }
    final frac = step == 2 ? e : step == 3 ? 1 - 0.5 * e : step == 4 ? 0.62 : 0.5 - 0.5 * e;
    final scope = metric.extractPath(0, metric.length * frac);
    c.drawPath(scope, Paint()
      ..color = const Color(0xFF263238)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round);
    final tip = metric.getTangentForOffset(metric.length * frac)!;
    c.drawCircle(tip.position, 7, Paint()..color = Colors.white);
    // ışık konisi
    final dir = tip.vector;
    final cone = Path()
      ..moveTo(tip.position.dx, tip.position.dy)
      ..lineTo(tip.position.dx + dir.dx * 40 - dir.dy * 16, tip.position.dy + dir.dy * 40 + dir.dx * 16)
      ..lineTo(tip.position.dx + dir.dx * 40 + dir.dy * 16, tip.position.dy + dir.dy * 40 - dir.dx * 16)
      ..close();
    c.drawPath(cone, Paint()..color = Colors.yellow.withValues(alpha: 0.35));
    // polip
    final polypPos = metric.getTangentForOffset(metric.length * 0.64)!.position + const Offset(0, -12);
    if (step < 4 || (step == 4 && t < 0.7)) {
      c.drawCircle(polypPos, 7, Paint()..color = const Color(0xFFD81B60));
    }
    if (step == 4) {
      c.drawCircle(polypPos, 14 - 8 * e, Paint()
        ..color = Colors.lightBlueAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
    }
    _text(c, ['', '', 'Kolonoskop çekuma ilerliyor', 'Geri çekilirken inceleme', 'Polip tel halkayla alınıyor', 'İşlem tamamlandı'][step], Offset(s.width / 2, s.height * 0.42), center: true);
  }

  // ---------- MR ----------
  void _mri(Canvas c, Size s) {
    final bore = Rect.fromCenter(center: Offset(s.width * 0.62, s.height * 0.5), width: s.width * 0.34, height: s.height * 0.72);
    c.drawRRect(RRect.fromRectAndRadius(bore, const Radius.circular(30)), Paint()..color = const Color(0xFFECEFF1));
    c.drawOval(Rect.fromCenter(center: bore.center, width: bore.width * 0.5, height: bore.height * 0.55), Paint()..color = const Color(0xFF37474F));
    // masa ve hasta
    final slide = step <= 1 ? 0.0 : step == 2 ? e : step == 5 ? 1 - e : 1.0;
    final tableX = s.width * 0.05 + slide * s.width * 0.38;
    final y = bore.center.dy + 8;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(tableX, y + 12, s.width * 0.42, 10), const Radius.circular(4)), Paint()..color = const Color(0xFF90A4AE));
    c.drawCircle(Offset(tableX + s.width * 0.38, y), 13, Paint()..color = const Color(0xFFFFCCBC));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(tableX + 12, y - 10, s.width * 0.32, 22), const Radius.circular(10)), Paint()..color = const Color(0xFF4FC3F7));
    if (step == 0) {
      final items = [Icons.key_rounded, Icons.watch_rounded, Icons.credit_card_rounded, Icons.smartphone_rounded];
      for (var k = 0; k < items.length; k++) {
        final tp = TextPainter(
          text: TextSpan(text: String.fromCharCode(items[k].codePoint), style: TextStyle(fontFamily: items[k].fontFamily, package: items[k].fontPackage, fontSize: 22, color: Colors.white.withValues(alpha: 1 - t))),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(c, Offset(s.width * 0.08 + k * 34, s.height * 0.12 - t * 20));
      }
      c.drawLine(Offset(s.width * 0.06, s.height * 0.18), Offset(s.width * 0.06 + 34 * 4, s.height * 0.05), Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 3);
    }
    if (step == 1) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(tableX + s.width * 0.12, y - 16, 60, 30), const Radius.circular(8)), Paint()
        ..color = Colors.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);
    }
    if (step == 3 || step == 4) {
      // manyetik alan çizgileri ve ses dalgaları
      for (var k = 0; k < 4; k++) {
        c.drawOval(Rect.fromCenter(center: bore.center, width: bore.width * (0.6 + k * 0.25), height: bore.height * (0.3 + k * 0.12)), Paint()
          ..color = Colors.purpleAccent.withValues(alpha: 0.35 - k * 0.07)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
      }
      for (var k = 0; k < 3; k++) {
        final r = 20.0 + ((t + k / 3) % 1.0) * 60;
        c.drawArc(Rect.fromCircle(center: Offset(bore.right + 10, bore.top + 20), radius: r), -0.6, 1.2, false, Paint()
          ..color = Colors.white.withValues(alpha: 1 - ((t + k / 3) % 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }
      // kesit görüntüsü oluşuyor
      final img = Rect.fromLTWH(s.width * 0.04, s.height * 0.06, s.width * 0.22, s.width * 0.22);
      c.drawRect(img, Paint()..color = Colors.black);
      final lines = (t * 20).floor();
      for (var k = 0; k < lines; k++) {
        final yy = img.top + k * img.height / 20;
        final w = math.sin(k / 20 * math.pi) * img.width * 0.8;
        c.drawRect(Rect.fromLTWH(img.center.dx - w / 2, yy, w, img.height / 20), Paint()..color = Colors.grey.shade400.withValues(alpha: 0.5 + 0.4 * math.sin(k * 1.3).abs()));
      }
      if (step == 4) {
        c.drawCircle(Offset(tableX + s.width * 0.25, y - 4), 4 + 3 * t, Paint()..color = Colors.greenAccent);
      }
    }
    _text(c, ['Metal eşyalar çıkarılır — radyasyon yok', 'Bobin yerleştirilir, kulak koruyucu takılır', 'Masa tünele kayıyor', 'Çekim: kıpırdamadan durun', 'Kontrast madde (gerekirse)', 'Çekim bitti'][step], Offset(s.width / 2, s.height - 24), center: true);
  }

  @override
  bool shouldRepaint(covariant ProcedurePainter o) => o.t != t || o.step != step || o.key != key;
}
