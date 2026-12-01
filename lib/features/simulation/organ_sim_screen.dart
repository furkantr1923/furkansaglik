import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/narration.dart';
import '../../core/widgets/ui.dart';
import '../anatomy/anatomy_viewer.dart';
import '../anatomy/engine/renderer.dart';
import '../anatomy/engine/scene3d.dart';

/// Organ simülasyonları: gerçek 3D anatomi modeli (BodyParts3D) üzerinde zamanlanmış deformasyon/renk animasyonu
/// + 2D açıklayıcı grafik + adım adım sesli anlatım. Tümü eğitim amaçlı ve şematiktir.
class OrganSimScreen extends StatefulWidget {
  const OrganSimScreen({super.key, this.initial = 'kalp'});
  final String initial;
  @override
  State<OrganSimScreen> createState() => _OrganSimScreenState();
}

class OrganSim {
  const OrganSim({
    required this.key,
    required this.title,
    required this.scene,
    required this.icon,
    required this.color,
    required this.rateLabel,
    required this.rateMin,
    required this.rateMax,
    required this.rateDefault,
    required this.rateUnit,
    required this.steps,
    required this.stepHighlights,
    required this.facts,
    required this.sources,
  });
  final String key, title, scene, rateLabel, rateUnit;
  final IconData icon;
  final Color color;
  final double rateMin, rateMax, rateDefault;
  final List<String> steps;
  final List<String?> stepHighlights; // her adımda vurgulanacak parça
  final List<(String, String)> facts;
  final List<SourceRef> sources;
}

const _heartParts = (
  ventricles: 'Kalp kası duvarları (karıncıklar)',
  atria: 'Kulakçıklar (atriyumlar)',
  valves: 'Kalp kapakçıkları',
  papillary: 'Papiller kaslar',
  coronary: 'Koroner arterler',
  veins: 'Kalp venleri',
  aorta: 'Aort',
  pulmonary: 'Pulmoner gövde ve üst ana toplardamar',
  chambers: 'Kalp boşlukları',
);

final organSims = <OrganSim>[
  OrganSim(
    key: 'kalp',
    title: 'Kalp döngüsü',
    scene: 'kalp',
    icon: Icons.favorite_rounded,
    color: AppColors.danger,
    rateLabel: 'Kalp hızı',
    rateMin: 40,
    rateMax: 180,
    rateDefault: 72,
    rateUnit: 'atım/dk',
    steps: const [
      'Kalp dört odacıklı bir kas pompasıdır: üstte iki kulakçık, altta iki karıncık bulunur. Sağ taraf kanı akciğerlere, sol taraf tüm vücuda pompalar.',
      'Her atım, sağ kulakçıktaki sinoatriyal düğümün ürettiği elektriksel uyarıyla başlar. Bu uyarı EKG\'de P dalgası olarak görülür ve kulakçıkların kasılmasını sağlar.',
      'Uyarı atriyoventriküler düğümde kısa bir süre bekletilir; böylece karıncıklar kanla dolmaya zaman bulur. Ardından elektrik karıncıklara yayılır: bu EKG\'deki QRS kompleksidir.',
      'Karıncıklar kasılır, mitral ve triküspit kapaklar kapanır, aort ve pulmoner kapaklar açılır. Sol karıncık kanı aorta, sağ karıncık pulmoner atardamara pompalar.',
      'Karıncıklar gevşer, bu dönem diyastoldür. EKG\'de T dalgası karıncıkların elektriksel olarak toparlanmasını gösterir. Kalp kası kendi kanını bu dönemde koroner arterlerden alır.',
      'Dinlenme halindeki erişkinde normal kalp hızı genellikle dakikada 60 ile 100 atım arasındadır. Kaydırıcıyla hızı değiştirerek döngünün nasıl kısaldığını izleyebilirsiniz.',
    ],
    stepHighlights: [null, _heartParts.atria, _heartParts.ventricles, _heartParts.aorta, _heartParts.coronary, null],
    facts: [('Günlük atım', '≈ 100.000'), ('Atım hacmi', '≈ 70 mL'), ('Dinlenme hızı', '60–100/dk')],
    sources: [
      SourceRef('NHLBI — How the Heart Works', 'https://www.nhlbi.nih.gov/health/heart'),
      SourceRef('American Heart Association — All About Heart Rate', 'https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse'),
    ],
  ),
  OrganSim(
    key: 'akciger',
    title: 'Solunum ve gaz değişimi',
    scene: 'akciger',
    icon: Icons.air_rounded,
    color: AppColors.info,
    rateLabel: 'Solunum hızı',
    rateMin: 6,
    rateMax: 30,
    rateDefault: 14,
    rateUnit: 'nefes/dk',
    steps: const [
      'Hava burun ve ağızdan girer, gırtlaktan geçerek soluk borusuna ulaşır. Soluk borusu iki ana bronşa ayrılır ve giderek incelen dallarla bronş ağacını oluşturur.',
      'Nefes alırken diyafram kasılıp aşağı iner, kaburgalar arası kaslar göğüs kafesini genişletir. Göğüs içindeki basınç düşer ve hava akciğerlere dolar.',
      'Bronş ağacının uçlarında milyonlarca küçük hava kesesi, yani alveol bulunur. Burada oksijen ince duvardan kılcal damarlara geçer, karbondioksit ise kandan havaya çıkar.',
      'Mavi ile gösterilen pulmoner arterler oksijeni az kanı kalpten akciğerlere taşır. Kırmızı ile gösterilen pulmoner venler oksijenlenmiş kanı kalbe geri götürür.',
      'Nefes verme dinlenme halinde çoğunlukla pasiftir: diyafram gevşer, akciğerlerin esnekliği havayı dışarı iter. Erişkinde dinlenme solunum hızı yaklaşık dakikada 12 ile 20 arasındadır.',
    ],
    stepHighlights: ['Soluk borusu ve bronş ağacı', 'Sağ akciğer (yaklaşık yüzey)', 'Sol akciğer (yaklaşık yüzey)', 'Pulmoner arterler (oksijeni az kan)', null],
    facts: [('Dinlenme solunumu', '12–20/dk'), ('Soluk hacmi', '≈ 500 mL'), ('Alveol', '≈ 300–500 milyon')],
    sources: [
      SourceRef('NHLBI — How the Lungs Work', 'https://www.nhlbi.nih.gov/health/lungs'),
      SourceRef('MedlinePlus — Vital Signs', 'https://medlineplus.gov/ency/article/002341.htm'),
    ],
  ),
  OrganSim(
    key: 'beyin',
    title: 'Beyin bölgeleri ve sinyal iletimi',
    scene: 'beyin',
    icon: Icons.psychology_rounded,
    color: AppColors.purple,
    rateLabel: 'Sinir iletim hızı',
    rateMin: 1,
    rateMax: 120,
    rateDefault: 60,
    rateUnit: 'm/sn',
    steps: const [
      'Beyin, yaklaşık 86 milyar sinir hücresinin elektriksel ve kimyasal sinyallerle haberleştiği bir ağdır. Sağdaki grafik bir sinir hücresinde aksiyon potansiyelini gösterir.',
      'Ön lob, yani frontal lob; planlama, karar verme, kişilik ve istemli hareketlerden sorumludur. Hareket korteksi bu lobun arka kısmındadır.',
      'Parietal lob dokunma, sıcaklık, ağrı gibi duyuları işler ve vücudun uzaydaki konumunu algılamamızı sağlar.',
      'Temporal lob işitme, dil anlama ve bellekle ilişkilidir. Derinindeki limbik yapılar duygular ve yeni anıların oluşmasında rol oynar.',
      'Oksipital lob görme merkezidir. Gözden gelen bilgiler burada şekil, renk ve hareket olarak işlenir.',
      'Beyincik denge, koordinasyon ve hareketlerin ince ayarını sağlar. Beyin sapı ise solunum, kalp hızı ve bilinç gibi yaşamsal işlevleri düzenler.',
      'Miyelin kılıfla kaplı sinir liflerinde sinyal saniyede 100 metreyi aşan hızlara ulaşabilir; miyelinsiz ince liflerde hız saniyede birkaç metredir. Kaydırıcıyla iletim hızını değiştirebilirsiniz.',
    ],
    stepHighlights: [null, 'Frontal lob', 'Parietal lob', 'Temporal lob', 'Oksipital lob', 'Beyincik', 'Ak madde ve korpus kallozum'],
    facts: [('Nöron sayısı', '≈ 86 milyar'), ('Dinlenme potansiyeli', '≈ −70 mV'), ('Beyin ağırlığı', '≈ 1,3–1,4 kg')],
    sources: [
      SourceRef('NINDS — Brain Basics: Know Your Brain', 'https://www.ninds.nih.gov/health-information/public-education/brain-basics/brain-basics-know-your-brain'),
      SourceRef('Azevedo ve ark. (2009) — J Comp Neurol, nöron sayısı', 'https://pubmed.ncbi.nlm.nih.gov/19226510/'),
    ],
  ),
  OrganSim(
    key: 'bobrek',
    title: 'Böbrek: süzme ve idrar oluşumu',
    scene: 'bobrek',
    icon: Icons.water_drop_rounded,
    color: AppColors.turquoise,
    rateLabel: 'Günlük sıvı alımı',
    rateMin: 0.5,
    rateMax: 3.5,
    rateDefault: 2,
    rateUnit: 'L/gün',
    steps: const [
      'Böbrekler bel hizasında, omurganın iki yanında bulunan fasulye biçimli organlardır. Kalbin pompaladığı kanın yaklaşık beşte biri böbreklere gider.',
      'Her böbrekte yaklaşık bir milyon nefron vardır. Nefronun başındaki glomerül adlı kılcal yumağı, kanı bir süzgeç gibi süzer; kan hücreleri ve proteinler kanda kalır.',
      'Süzüntü tübüllerden geçerken su, glikoz, tuzlar ve diğer gerekli maddelerin büyük kısmı kana geri emilir. Atık maddeler ve fazla su idrar olarak kalır.',
      'Böbrekler günde yaklaşık 140–150 litre kanı süzer, ancak yalnızca 1–2 litre idrar oluşur. Bu oran sıvı alımına göre değişir; kaydırıcıyla bunu deneyebilirsiniz.',
      'İdrar üreterlerden dalga şeklindeki kasılmalarla, yani peristaltizmle, idrar kesesine taşınır. Kese dolduğunda işeme refleksi tetiklenir.',
      'Böbrekler ayrıca kan basıncını düzenleyen, kırmızı kan hücresi üretimini uyaran hormonlar salgılar ve D vitaminini aktif hale getirir.',
    ],
    stepHighlights: ['Böbrekler', 'Böbrek atardamarları ve aort', 'Böbrekler', 'Böbrekler', 'Üreterler', 'Böbrek üstü bezleri'],
    facts: [('Nefron', '≈ 1 milyon/böbrek'), ('Günlük süzme', '≈ 140–150 L'), ('Günlük idrar', '≈ 1–2 L')],
    sources: [
      SourceRef('NIDDK — Your Kidneys & How They Work', 'https://www.niddk.nih.gov/health-information/kidney-disease/kidneys-how-they-work'),
    ],
  ),
  OrganSim(
    key: 'sindirim',
    title: 'Sindirim yolculuğu',
    scene: 'sindirim',
    icon: Icons.restaurant_rounded,
    color: AppColors.orange,
    rateLabel: 'Animasyon hızı',
    rateMin: 0.5,
    rateMax: 3,
    rateDefault: 1,
    rateUnit: '×',
    steps: const [
      'Sindirim ağızda başlar: dişler besini parçalar, tükürükteki enzimler nişastayı sindirmeye başlar. Yutulan lokma yemek borusuna geçer.',
      'Yemek borusu, dalga şeklindeki kasılmalarla, yani peristaltizmle, lokmayı birkaç saniyede mideye iletir.',
      'Mide, asit ve enzimlerle besini karıştırarak kimus adı verilen yarı sıvı bir karışıma dönüştürür ve bunu yavaş yavaş ince bağırsağa bırakır.',
      'Karaciğerin ürettiği ve safra kesesinde depolanan safra yağları parçalar. Pankreas, proteinleri, yağları ve karbonhidratları sindiren enzimleri ince bağırsağa salgılar.',
      'Besinlerin büyük kısmı ince bağırsakta emilir. Uzunluğu birkaç metreyi bulan ince bağırsağın iç yüzeyi, emilim yüzeyini artıran milyonlarca küçük çıkıntıyla kaplıdır.',
      'Kalın bağırsak su ve tuzları emer, bağırsak bakterileri sindirilemeyen lifleri işler. Kalan atık dışkı olarak atılır. Tüm süreç kişiden kişiye değişmekle birlikte genellikle birkaç gün sürer.',
    ],
    stepHighlights: ['Yemek borusu', 'Yemek borusu', 'Mide', 'Pankreas', 'İnce bağırsak', 'Kalın bağırsak'],
    facts: [('Yemek borusu geçişi', 'birkaç saniye'), ('Mide boşalması', 'birkaç saat'), ('Toplam süreç', 'genellikle 1–3 gün')],
    sources: [
      SourceRef('NIDDK — Your Digestive System & How It Works', 'https://www.niddk.nih.gov/health-information/digestive-diseases/digestive-system-how-it-works'),
    ],
  ),
];

class _OrganSimScreenState extends State<OrganSimScreen> with SingleTickerProviderStateMixin {
  late OrganSim _sim = organSims.firstWhere((s) => s.key == widget.initial, orElse: () => organSims.first);
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(hours: 6))..forward();
  final _view = ViewController();
  late NarrationController _narr = _makeNarration();
  late double _rate = _sim.rateDefault;
  bool _running = true;

  double get _t => _clock.value * 6 * 3600; // saniye

  NarrationController _makeNarration() => NarrationController(_sim.steps, onStep: (i) {
        _view.update(() {
          _view.highlighted = _sim.stepHighlights.length > i ? _sim.stepHighlights[i] : null;
          _view.focusHighlight = _sim.key == 'beyin' && _view.highlighted != null;
        });
      });

  @override
  void initState() {
    super.initState();
    _configure();
  }

  void _select(OrganSim s) {
    _narr.pause();
    _narr.dispose();
    setState(() {
      _sim = s;
      _rate = s.rateDefault;
      _narr = _makeNarration();
    });
    _configure();
  }

  void _configure() {
    _view
      ..reset()
      ..highlighted = null
      ..focusHighlight = false
      ..xray = 0
      ..autoRotate = false
      ..yaw = _sim.key == 'beyin' ? -0.9 : 0;
    _view.partScale = (p) => SimMath.scale(_sim.key, p.name, _t, _rate);
    _view.partTint = (p) => SimMath.tint(_sim.key, p, _t, _rate);
    _view.repaint();
  }

  void _toggleRun() {
    setState(() => _running = !_running);
    if (_running) {
      _clock.forward();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _narr.dispose();
    _clock.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final viewer = ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: wide ? 520 : 340,
        child: Stack(children: [
          Positioned.fill(
            child: SceneLoader(
              key: ValueKey(_sim.scene),
              name: _sim.scene,
              builder: (c, scene) => AnatomyViewer(scene: scene, controller: _view, animate: true),
            ),
          ),
          Positioned(
            left: 12,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(10)),
              child: AnimatedBuilder(
                animation: _clock,
                builder: (_, _) => Text(SimMath.phaseLabel(_sim.key, _t, _rate), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: 6,
            child: Row(children: [
              IconButton.filledTonal(tooltip: _running ? 'Animasyonu durdur' : 'Animasyonu sürdür', onPressed: _toggleRun, icon: Icon(_running ? Icons.pause_rounded : Icons.play_arrow_rounded)),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: 'Döndür',
                onPressed: () => _view.update(() => _view.autoRotate = !_view.autoRotate),
                icon: const Icon(Icons.threesixty_rounded),
              ),
            ]),
          ),
        ]),
      ),
    );
    final panel = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          height: 190,
          child: AnimatedBuilder(
            animation: Listenable.merge([_clock, _narr]),
            builder: (_, _) => CustomPaint(painter: Sim2DPainter(_sim.key, _t, _rate, _narr.index, Theme.of(context).brightness == Brightness.dark), size: Size.infinite),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Text(_sim.rateLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(
          child: Slider(
            value: _rate,
            min: _sim.rateMin,
            max: _sim.rateMax,
            divisions: ((_sim.rateMax - _sim.rateMin) * (_sim.rateMax <= 5 ? 10 : 1)).round(),
            label: '${_fmt(_rate)} ${_sim.rateUnit}',
            onChanged: (v) => setState(() => _rate = v),
          ),
        ),
        SizedBox(width: 92, child: Text('${_fmt(_rate)} ${_sim.rateUnit}', textAlign: TextAlign.right)),
      ]),
      if (_sim.key == 'kalp' && (_rate < 60 || _rate > 100))
        InfoBanner(_rate < 60 ? 'Dinlenmede 60/dk altı: bradikardi olarak adlandırılır. Sporcularda normal olabilir; baş dönmesi/bayılma varsa hekime başvurun.' : 'Dinlenmede 100/dk üstü: taşikardi olarak adlandırılır. Egzersizde normaldir; dinlenmede sürekli ise hekime danışın.', kind: BannerKind.warning),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final f in _sim.facts) Chip(avatar: Icon(Icons.info_outline_rounded, size: 18, color: _sim.color), label: Text('${f.$1}: ${f.$2}')),
      ]),
    ]);
    return ModuleScaffold(
      title: 'Organ Simülasyonları',
      subtitle: _sim.title,
      icon: Icons.animation_rounded,
      color: CategoryColors.education,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final s in organSims)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(avatar: Icon(s.icon, size: 18, color: s.color), label: Text(s.title), selected: s.key == _sim.key, onSelected: (_) => _select(s)),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 6, child: viewer), const SizedBox(width: 16), Expanded(flex: 5, child: panel)])
        else ...[viewer, const SizedBox(height: 12), panel],
        const SectionTitle('Sesli anlatım', icon: Icons.record_voice_over_rounded),
        NarrationBar(controller: _narr),
        const SizedBox(height: 8),
        const InfoBanner('Animasyonlar eğitim amaçlı basitleştirilmiştir; hareket büyüklükleri ve zamanlamalar şematiktir. 3D modeller BodyParts3D (CC BY-SA 2.1 JP) veri setinden üretilmiştir.'),
        const SizedBox(height: 8),
        SourceList(_sim.sources),
      ]),
    );
  }

  String _fmt(double v) => v >= 10 ? v.round().toString() : v.toStringAsFixed(1).replaceAll('.', ',');
}

/// Simülasyonların zamana bağlı matematiği (test edilebilir, saf fonksiyonlar).
class SimMath {
  SimMath._();

  /// Kalp döngüsü evresi 0..1 (0 = P dalgası başlangıcı).
  static double heartPhase(double t, double bpm) => (t * bpm / 60) % 1.0;

  static String heartPhaseName(double p) => p < 0.15
      ? 'Kulakçık sistolü (P dalgası)'
      : p < 0.45
          ? 'Karıncık sistolü (QRS → T)'
          : 'Diyastol (dolum)';

  /// Solunum: 0..1 akciğer hacmi (nefes alma süresi döngünün %40'ı).
  static double lungVolume(double t, double rate) {
    final p = (t * rate / 60) % 1.0;
    if (p < 0.4) return math.pow(math.sin(p / 0.4 * math.pi / 2), 2).toDouble();
    return math.pow(math.cos((p - 0.4) / 0.6 * math.pi / 2), 2).toDouble();
  }

  static double ecg(double p) {
    double g(double c, double w, double a) => a * math.exp(-math.pow((p - c) / w, 2));
    return g(0.08, 0.025, 0.15) + g(0.165, 0.008, -0.12) + g(0.18, 0.01, 1.0) + g(0.197, 0.01, -0.25) + g(0.38, 0.04, 0.3);
  }

  /// Aksiyon potansiyeli (mV) — 0..1 evre.
  static double actionPotential(double p) {
    if (p < 0.2) return -70;
    if (p < 0.27) return -70 + (p - 0.2) / 0.07 * 100; // depolarizasyon → +30
    if (p < 0.4) return 30 - (p - 0.27) / 0.13 * 110; // repolarizasyon → -80
    if (p < 0.6) return -80 + (p - 0.4) / 0.2 * 10; // hiperpolarizasyon toparlanma
    return -70;
  }

  static double scale(String sim, String part, double t, double rate) {
    switch (sim) {
      case 'kalp':
        final p = heartPhase(t, rate);
        if (part == _heartParts.atria) return p < 0.15 ? 1 - 0.09 * math.sin(math.pi * p / 0.15) : 1;
        if (part == _heartParts.ventricles || part == _heartParts.papillary || part == _heartParts.chambers) {
          return p >= 0.15 && p < 0.45 ? 1 - 0.075 * math.sin(math.pi * (p - 0.15) / 0.3) : 1;
        }
        if (part == _heartParts.aorta || part == _heartParts.pulmonary) return p >= 0.2 && p < 0.5 ? 1 + 0.035 * math.sin(math.pi * (p - 0.2) / 0.3) : 1;
        return 1;
      case 'akciger':
        final v = lungVolume(t, rate);
        if (part.contains('akciğer')) return 0.95 + 0.09 * v;
        if (part.contains('bronş')) return 0.98 + 0.04 * v;
        return 1;
      case 'bobrek':
        if (part == 'İdrar kesesi') return 0.8 + 0.35 * bladderFill(t, rate);
        if (part == 'Böbrek atardamarları ve aort') {
          final p = heartPhase(t, 72);
          return p >= 0.2 && p < 0.5 ? 1 + 0.03 * math.sin(math.pi * (p - 0.2) / 0.3) : 1;
        }
        return 1;
      case 'sindirim':
        final w = math.sin(t * 2.2 * rate);
        if (part == 'Mide') return 1 + 0.03 * w;
        if (part.contains('bağırsak')) return 1 + 0.018 * math.sin(t * 1.6 * rate + (part.startsWith('İnce') ? 0 : 1.5));
        if (part == 'Yemek borusu') return 1 + 0.03 * math.max(0, math.sin(t * 3 * rate));
        return 1;
      default:
        return 1;
    }
  }

  /// İdrar kesesi doluluk 0..1 — sıvı alımı arttıkça daha hızlı dolar (şematik: dakika yerine saniye ölçeği).
  static double bladderFill(double t, double litersPerDay) {
    final period = 24 / litersPerDay; // sn
    final p = (t % period) / period;
    return p < 0.85 ? p / 0.85 : 1 - (p - 0.85) / 0.15;
  }

  static Color? tint(String sim, Part3D p, double t, double rate) {
    Color mix(Color target, double k) => Color.lerp(Color(p.argb), target, k.clamp(0, 1))!;
    switch (sim) {
      case 'kalp':
        final ph = heartPhase(t, rate);
        if (p.name == _heartParts.coronary) return mix(const Color(0xFFFF1744), ph > 0.45 ? 0.8 : 0.2);
        if (p.name == _heartParts.ventricles && ph >= 0.15 && ph < 0.45) return mix(const Color(0xFFFF5252), 0.6);
        if (p.name == _heartParts.atria && ph < 0.15) return mix(const Color(0xFFFF8A80), 0.7);
        return null;
      case 'akciger':
        final v = lungVolume(t, rate);
        if (p.name.startsWith('Pulmoner arter')) return mix(const Color(0xFF2962FF), 0.8);
        if (p.name.startsWith('Pulmoner ven')) return mix(const Color(0xFFD50000), 0.8);
        if (p.name.contains('akciğer')) return mix(const Color(0xFFFFCDD2), 0.3 + 0.4 * v);
        return null;
      case 'beyin':
        // yayılan sinyal dalgası: lob sırasına göre faz kayması
        const order = ['Frontal lob', 'Parietal lob', 'Temporal lob', 'Oksipital lob', 'İnsula', 'Limbik sistem', 'Beyincik', 'Beyin sapı'];
        final i = order.indexOf(p.name);
        if (i < 0) return null;
        final w = math.sin(t * (1 + rate / 40) - i * 0.8);
        return w > 0.6 ? mix(const Color(0xFFFFD54F), (w - 0.6) * 2) : null;
      case 'bobrek':
        if (p.name == 'Üreterler') {
          final w = math.sin(t * 2.5);
          return w > 0.5 ? mix(const Color(0xFFFFEB3B), (w - 0.5) * 1.6) : null;
        }
        if (p.name == 'İdrar kesesi') return mix(const Color(0xFFFFEE58), 0.2 + 0.5 * bladderFill(t, rate));
        if (p.name == 'Böbrekler') return mix(const Color(0xFFE57373), 0.25 + 0.15 * math.sin(t * 2));
        return null;
      case 'sindirim':
        // besin bolusunun bulunduğu organ: döngüsel yolculuk
        const route = ['Yemek borusu', 'Mide', 'İnce bağırsak', 'Kalın bağırsak'];
        final idx = ((t * rate / 4) % route.length).floor();
        if (p.name == route[idx]) return mix(const Color(0xFFFFB74D), 0.75);
        return null;
    }
    return null;
  }

  static String phaseLabel(String sim, double t, double rate) {
    switch (sim) {
      case 'kalp':
        return heartPhaseName(heartPhase(t, rate));
      case 'akciger':
        final p = (t * rate / 60) % 1.0;
        return p < 0.4 ? 'Nefes alma (inspirasyon)' : 'Nefes verme (ekspirasyon)';
      case 'beyin':
        return 'Sinyal iletimi • ${rate.round()} m/sn';
      case 'bobrek':
        final f = bladderFill(t, rate);
        final p = (t % (24 / rate)) / (24 / rate);
        return p >= 0.85 ? 'İşeme (kese boşalıyor)' : 'İdrar kesesi %${(f * 100).round()} dolu';
      case 'sindirim':
        const route = ['Yemek borusu', 'Mide', 'İnce bağırsak', 'Kalın bağırsak'];
        return 'Besin şu an: ${route[((t * rate / 4) % route.length).floor()]}';
    }
    return '';
  }
}

/// Her simülasyonun 2D açıklayıcı grafiği.
class Sim2DPainter extends CustomPainter {
  Sim2DPainter(this.sim, this.t, this.rate, this.step, this.dark);
  final String sim;
  final double t, rate;
  final int step;
  final bool dark;

  Color get fg => dark ? Colors.white70 : AppColors.navy;

  void _label(Canvas c, String s, Offset o, {double size = 11, Color? color, FontWeight w = FontWeight.w500, TextAlign align = TextAlign.left}) {
    final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(color: color ?? fg, fontSize: size, fontWeight: w, fontFamily: 'Inter')), textDirection: TextDirection.ltr, textAlign: align)..layout(maxWidth: 220);
    tp.paint(c, align == TextAlign.center ? o - Offset(tp.width / 2, 0) : o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (sim) {
      case 'kalp':
        _ecg(canvas, size);
      case 'akciger':
        _lung(canvas, size);
      case 'beyin':
        _neuron(canvas, size);
      case 'bobrek':
        _nephron(canvas, size);
      case 'sindirim':
        _digest(canvas, size);
    }
  }

  void _ecg(Canvas c, Size s) {
    _label(c, 'EKG (şematik) • ${rate.round()} atım/dk', const Offset(0, 0), w: FontWeight.w700, size: 12);
    final grid = Paint()..color = AppColors.danger.withValues(alpha: 0.10);
    for (var x = 0.0; x < s.width; x += 12) {
      c.drawLine(Offset(x, 20), Offset(x, s.height), grid);
    }
    for (var y = 20.0; y < s.height; y += 12) {
      c.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    final beats = 3.0; // pencerede gösterilen atım
    final period = 60 / rate;
    final window = beats * period;
    final now = t % window;
    final mid = 20 + (s.height - 20) * 0.62, amp = (s.height - 20) * 0.5;
    final path = Path();
    for (var i = 0; i <= s.width; i++) {
      final tt = i / s.width * window;
      final y = mid - SimMath.ecg((tt / period) % 1) * amp;
      i == 0 ? path.moveTo(0, y) : path.lineTo(i.toDouble(), y);
    }
    c.drawPath(path, Paint()
      ..color = AppColors.danger
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    final cx = now / window * s.width;
    c.drawLine(Offset(cx, 20), Offset(cx, s.height), Paint()
      ..color = fg.withValues(alpha: 0.5)
      ..strokeWidth = 1.5);
    final ph = SimMath.heartPhase(t, rate);
    c.drawCircle(Offset(cx, mid - SimMath.ecg(ph) * amp), 5, Paint()..color = AppColors.danger);
    _label(c, 'P', Offset(0.08 * s.width / beats - 3, mid - 0.15 * amp - 18), size: 10);
    _label(c, 'QRS', Offset(0.18 * s.width / beats - 8, mid - amp - 16), size: 10);
    _label(c, 'T', Offset(0.38 * s.width / beats - 3, mid - 0.3 * amp - 18), size: 10);
    _label(c, SimMath.heartPhaseName(ph), Offset(6, s.height - 18), size: 11, color: AppColors.danger, w: FontWeight.w700);
  }

  void _lung(Canvas c, Size s) {
    final v = SimMath.lungVolume(t, rate);
    _label(c, 'Diyafram ve akciğer hacmi', const Offset(0, 0), w: FontWeight.w700, size: 12);
    // sol: göğüs kafesi + diyafram
    final w = s.width * 0.42, h = s.height - 24;
    final box = Rect.fromLTWH(10, 24, w - 20, h);
    final ribs = Paint()
      ..color = fg.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final chestW = box.width * (0.86 + 0.08 * v);
    final chest = Rect.fromCenter(center: Offset(box.center.dx, box.top + box.height * 0.45), width: chestW, height: box.height * 0.85);
    c.drawOval(chest, ribs);
    final lungP = Paint()..color = const Color(0xFFF48FB1).withValues(alpha: 0.55 + 0.25 * v);
    final lw = chestW * (0.36 + 0.04 * v), lh = box.height * (0.52 + 0.12 * v);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(chest.center.dx - lw - 4, chest.top + 18, lw, lh), const Radius.circular(30)), lungP);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(chest.center.dx + 4, chest.top + 18, lw, lh), const Radius.circular(30)), lungP);
    c.drawLine(Offset(chest.center.dx, chest.top), Offset(chest.center.dx, chest.top + 24), ribs..strokeWidth = 4);
    final dy = chest.top + 18 + lh + 4;
    final dia = Path()
      ..moveTo(chest.left + 6, dy + 10)
      ..quadraticBezierTo(chest.center.dx, dy - 26 + 22 * v, chest.right - 6, dy + 10);
    c.drawPath(dia, Paint()
      ..color = AppColors.orange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4);
    _label(c, 'Diyafram', Offset(chest.center.dx, dy + 12), size: 10, align: TextAlign.center, color: AppColors.orange);
    // sağ: spirogram
    final g = Rect.fromLTWH(w + 10, 30, s.width - w - 14, s.height - 46);
    final axis = Paint()
      ..color = fg.withValues(alpha: 0.3)
      ..strokeWidth = 1;
    c.drawLine(g.bottomLeft, g.bottomRight, axis);
    c.drawLine(g.bottomLeft, g.topLeft, axis);
    final period = 60 / rate, window = period * 2.5;
    final path = Path();
    for (var i = 0; i <= g.width; i++) {
      final tt = t - window + i / g.width * window;
      final y = g.bottom - SimMath.lungVolume(tt, rate) * g.height * 0.9;
      i == 0 ? path.moveTo(g.left, y) : path.lineTo(g.left + i, y);
    }
    c.drawPath(path, Paint()
      ..color = AppColors.info
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    c.drawCircle(Offset(g.right, g.bottom - v * g.height * 0.9), 5, Paint()..color = AppColors.info);
    _label(c, 'Hacim ↑   soluk hacmi ≈ 500 mL', Offset(g.left + 4, g.top - 16), size: 10);
    _label(c, 'zaman →', Offset(g.right - 44, g.bottom + 2), size: 10);
  }

  void _neuron(Canvas c, Size s) {
    _label(c, 'Sinir hücresi ve aksiyon potansiyeli', const Offset(0, 0), w: FontWeight.w700, size: 12);
    // nöron çizimi (üst yarı)
    final y = 52.0, x0 = 30.0, x1 = s.width - 30;
    final body = Paint()..color = AppColors.purple.withValues(alpha: 0.7);
    c.drawCircle(Offset(x0, y), 14, body);
    for (var k = 0; k < 6; k++) {
      final a = k / 6 * math.pi * 2 + 0.5;
      c.drawLine(Offset(x0, y), Offset(x0 + math.cos(a) * 26, y + math.sin(a) * 22), body..strokeWidth = 2);
    }
    c.drawLine(Offset(x0 + 14, y), Offset(x1, y), Paint()
      ..color = fg.withValues(alpha: 0.5)
      ..strokeWidth = 3);
    // miyelin segmentleri
    final my = Paint()..color = const Color(0xFFFFF59D).withValues(alpha: dark ? 0.6 : 0.95);
    for (var x = x0 + 30; x < x1 - 20; x += 46) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x + 18, y), width: 36, height: 12), const Radius.circular(6)), my);
    }
    // sinyal noktası: hız ∝ rate
    final travel = ((t * (0.2 + rate / 60)) % 1.0);
    c.drawCircle(Offset(x0 + 14 + travel * (x1 - x0 - 14), y), 6, Paint()..color = const Color(0xFFFFC107));
    _label(c, 'Hücre gövdesi', Offset(x0 - 26, y + 22), size: 10);
    _label(c, 'Miyelin kılıf', Offset(x0 + 60, y + 10), size: 10);
    _label(c, 'Akson ucu → sinaps', Offset(x1 - 110, y + 10), size: 10);
    // AP grafiği (alt yarı)
    final g = Rect.fromLTWH(30, 96, s.width - 40, s.height - 104);
    double yOf(double mv) => g.top + (40 - mv) / 130 * g.height;
    c.drawLine(Offset(g.left, yOf(-70)), Offset(g.right, yOf(-70)), Paint()
      ..color = fg.withValues(alpha: 0.25)
      ..strokeWidth = 1);
    final path = Path();
    for (var i = 0; i <= g.width; i++) {
      final mv = SimMath.actionPotential(i / g.width);
      i == 0 ? path.moveTo(g.left, yOf(mv)) : path.lineTo(g.left + i, yOf(mv));
    }
    c.drawPath(path, Paint()
      ..color = AppColors.purple
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    final ph = (t * 0.35) % 1.0;
    c.drawCircle(Offset(g.left + ph * g.width, yOf(SimMath.actionPotential(ph))), 4.5, Paint()..color = const Color(0xFFFFC107));
    _label(c, '+30 mV', Offset(0, yOf(30) - 6), size: 9);
    _label(c, '−70 mV', Offset(0, yOf(-70) - 6), size: 9);
  }

  void _nephron(Canvas c, Size s) {
    _label(c, 'Nefron (şematik) — süzme ve geri emilim', const Offset(0, 0), w: FontWeight.w700, size: 12);
    final pts = <Offset>[
      Offset(s.width * 0.12, s.height * 0.40), // glomerül
      Offset(s.width * 0.28, s.height * 0.32),
      Offset(s.width * 0.40, s.height * 0.45),
      Offset(s.width * 0.42, s.height * 0.88), // Henle alt
      Offset(s.width * 0.52, s.height * 0.88),
      Offset(s.width * 0.55, s.height * 0.42),
      Offset(s.width * 0.70, s.height * 0.30),
      Offset(s.width * 0.82, s.height * 0.40),
      Offset(s.width * 0.86, s.height * 0.95), // toplayıcı kanal
    ];
    final tube = Paint()
      ..color = AppColors.turquoise.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    c.drawPath(path, tube);
    c.drawCircle(pts[0], 20, Paint()..color = const Color(0xFFE57373).withValues(alpha: 0.85));
    c.drawCircle(pts[0], 20, Paint()
      ..color = AppColors.turquoise
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    // akan parçacıklar
    final metrics = path.computeMetrics().first;
    final speed = 0.08 + rate * 0.04;
    for (var k = 0; k < 14; k++) {
      final f = ((t * speed + k / 14) % 1.0);
      final tan = metrics.getTangentForOffset(f * metrics.length);
      if (tan == null) continue;
      // geri emilim: ilerledikçe parçacıkların bir kısmı kaybolur
      final keep = k % 3 != 0 || f < 0.35;
      if (!keep) continue;
      c.drawCircle(tan.position, 3, Paint()..color = f > 0.8 ? const Color(0xFFFFD600) : Colors.white);
    }
    _label(c, 'Glomerül\n(süzme)', pts[0] + const Offset(-26, 24), size: 10);
    _label(c, 'Proksimal tübül\n(geri emilim)', pts[1] + const Offset(-10, -34), size: 10);
    _label(c, 'Henle kulpu', pts[3] + const Offset(-70, -8), size: 10);
    _label(c, 'Distal tübül', pts[6] + const Offset(-20, -22), size: 10);
    _label(c, 'Toplayıcı kanal → idrar', pts[8] + const Offset(-150, -14), size: 10, color: const Color(0xFFF9A825));
  }

  void _digest(Canvas c, Size s) {
    _label(c, 'Besin yolculuğu (yaklaşık, kişiye göre değişir)', const Offset(0, 0), w: FontWeight.w700, size: 12);
    const stages = [
      ('Ağız', 'sn–dk', Color(0xFFFFCC80)),
      ('Yemek borusu', 'birkaç sn', Color(0xFFFFB74D)),
      ('Mide', 'birkaç saat', Color(0xFFFF8A65)),
      ('İnce bağırsak', 'birkaç saat', Color(0xFFF06292)),
      ('Kalın bağırsak', '1–2 gün', Color(0xFFBA68C8)),
    ];
    final route = ['Yemek borusu', 'Mide', 'İnce bağırsak', 'Kalın bağırsak'];
    final cur = route[((t * rate / 4) % route.length).floor()];
    final y = s.height * 0.42, x0 = 8.0, wTot = s.width - 16;
    final ws = [0.12, 0.14, 0.22, 0.24, 0.28];
    var x = x0;
    for (var i = 0; i < stages.length; i++) {
      final w = wTot * ws[i];
      final active = stages[i].$1 == cur;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, y - (active ? 22 : 16), w - 4, active ? 44 : 32), const Radius.circular(10));
      c.drawRRect(r, Paint()..color = stages[i].$3.withValues(alpha: active ? 1 : 0.45));
      _label(c, stages[i].$1, Offset(x + (w - 4) / 2, y - 7), size: 10, w: FontWeight.w700, align: TextAlign.center, color: AppColors.navy);
      _label(c, stages[i].$2, Offset(x + (w - 4) / 2, y + 28), size: 10, align: TextAlign.center);
      x += w;
    }
    _label(c, 'Şu an: $cur', Offset(s.width / 2, s.height - 22), size: 12, w: FontWeight.w700, align: TextAlign.center, color: AppColors.orange);
  }

  @override
  bool shouldRepaint(covariant Sim2DPainter o) => true;
}
