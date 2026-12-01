import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/ui.dart';
import '../home/home_shell.dart';
import 'lock_screen.dart';

/// İlk açılış: ad, soyad, doğum tarihi → kapsamlı sağlık profili → hedefler → ana ekran.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;
  final _forms = List.generate(5, (_) => GlobalKey<FormState>());

  // Adım 1
  final _first = TextEditingController(), _last = TextEditingController(), _birth = TextEditingController();
  String? _sex;
  // Adım 2
  final _height = TextEditingController(), _weight = TextEditingController(), _waist = TextEditingController();
  String? _blood, _activity, _alcohol;
  bool _smoker = false;
  // Adım 3
  final Set<String> _chronic = {}, _allergies = {}, _family = {};
  final _meds = TextEditingController(), _otherChronic = TextEditingController(), _otherAllergy = TextEditingController();
  // Adım 4
  final Set<String> _goals = {};
  bool _accepted = false;
  bool _saving = false;

  static const bloodTypes = ['0 Rh+', '0 Rh-', 'A Rh+', 'A Rh-', 'B Rh+', 'B Rh-', 'AB Rh+', 'AB Rh-', 'Bilmiyorum'];
  static const activities = ['Hareketsiz', 'Az hareketli', 'Orta derecede aktif', 'Çok aktif'];
  static const chronicOptions = ['Hipertansiyon', 'Tip 2 diyabet', 'Tip 1 diyabet', 'Astım', 'KOAH', 'Koroner arter hastalığı', 'Kalp yetmezliği', 'Hipotiroidi', 'Hipertiroidi', 'Migren', 'Epilepsi', 'Kronik böbrek hastalığı', 'Romatoid artrit', 'Osteoporoz', 'Depresyon', 'Anksiyete bozukluğu', 'Yüksek kolesterol', 'Reflü'];
  static const allergyOptions = ['Penisilin', 'Sülfonamid', 'Aspirin / NSAİİ', 'Fıstık', 'Kabuklu deniz ürünleri', 'Süt', 'Yumurta', 'Polen', 'Ev tozu akarı', 'Arı sokması', 'Lateks', 'Gluten'];
  static const familyOptions = ['Kalp hastalığı', 'Hipertansiyon', 'Diyabet', 'Meme kanseri', 'Kolon kanseri', 'Prostat kanseri', 'İnme', 'Alzheimer', 'Osteoporoz', 'Tiroid hastalığı', 'Böbrek hastalığı'];
  static const goalOptions = ['Kilo vermek', 'Kilo almak', 'Daha iyi uyku', 'Daha fazla hareket', 'Stres yönetimi', 'Tansiyon kontrolü', 'Kan şekeri kontrolü', 'Sağlıklı beslenme', 'Sigarayı bırakmak', 'Düzenli check-up', 'Kas kazanmak', 'Daha fazla su içmek'];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _next() {
    if (_index > 0 && _index < 4 && !(_forms[_index].currentState?.validate() ?? true)) return;
    if (_index == 1 && _sex == null) {
      toast(context, 'Lütfen cinsiyet seçin (veya "Belirtmek istemiyorum").', error: true);
      return;
    }
    if (_index < 5) {
      _page.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  Future<void> _finish() async {
    if (!_accepted) {
      toast(context, 'Devam etmek için bilgilendirmeyi onaylayın.', error: true);
      return;
    }
    setState(() => _saving = true);
    final st = context.read<AppState>();
    final repo = st.repo;
    final p = Profile(
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      birthDate: TrFormat.parseDate(_birth.text)!,
      sex: _sex,
      heightCm: TrFormat.parseNum(_height.text),
      bloodType: _blood == 'Bilmiyorum' ? null : _blood,
      activityLevel: _activity,
      smoker: _smoker,
      alcohol: _alcohol,
      goals: _goals.toList(),
    );
    final now = DateTime.now();
    final w = TrFormat.parseNum(_weight.text);
    if (w != null) await repo.addMeasurement(Measurement(type: 'weight', value: w, unit: 'kg', at: now));
    final h = p.heightCm;
    if (h != null) await repo.addMeasurement(Measurement(type: 'height', value: h, unit: 'cm', at: now));
    final waist = TrFormat.parseNum(_waist.text);
    if (waist != null) await repo.addMeasurement(Measurement(type: 'waist', value: waist, unit: 'cm', at: now));
    final chronic = {..._chronic, ..._split(_otherChronic.text)};
    for (final c in chronic) {
      await repo.saveCondition(Condition(kind: 'kronik', name: c));
    }
    final allergies = {..._allergies, ..._split(_otherAllergy.text)};
    for (final a in allergies) {
      await repo.saveCondition(Condition(kind: 'alerji', name: a));
    }
    for (final f in _family) {
      await repo.saveCondition(Condition(kind: 'aile', name: f, relation: 'Birinci derece yakın'));
    }
    for (final m in _split(_meds.text)) {
      await repo.saveMedication(Medication(name: m, startDate: now, reminders: false));
    }
    await repo.setSetting('water_target_ml', _goals.contains('Daha fazla su içmek') ? '2500' : '2000');
    await st.saveProfile(p);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  Iterable<String> _split(String s) => s.split(RegExp(r'[,\n;]')).map((e) => e.trim()).where((e) => e.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final steps = ['Hoş geldiniz', 'Kimlik', 'Vücut ve yaşam', 'Sağlık geçmişi', 'Hedefler', 'Özet'];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(children: [
                  const BrandWordmark(compact: true),
                  const Spacer(),
                  Text('${_index + 1}/${steps.length}', style: t.textTheme.labelLarge),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (_index + 1) / steps.length),
                    duration: const Duration(milliseconds: 400),
                    builder: (c, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: AppColors.turquoise.withValues(alpha: 0.15)),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [_welcome(), _identity(), _body(), _history(), _goalsStep(), _summary()],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(children: [
                  if (_index > 0)
                    OutlinedButton(
                      onPressed: () => _page.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                      child: const Text('Geri'),
                    ),
                  const Spacer(),
                  if (_index < 5)
                    FilledButton.icon(onPressed: _next, icon: const Icon(Icons.arrow_forward_rounded), label: Text(_index == 0 ? 'Başlayalım' : 'Devam'))
                  else
                    FilledButton.icon(
                      onPressed: _saving ? null : _finish,
                      icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_rounded),
                      label: const Text('Profili oluştur'),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _wrap(String title, String subtitle, List<Widget> children, {GlobalKey<FormState>? form}) {
    final t = Theme.of(context);
    final col = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: t.textTheme.headlineSmall),
      const SizedBox(height: 6),
      Text(subtitle, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 20),
      ...children,
    ]);
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: form == null ? col : Form(key: form, child: col));
  }

  Widget _welcome() {
    final t = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        const SizedBox(height: 12),
        const BrandLogo(size: 110, glow: 0.5),
        const SizedBox(height: 22),
        Text('FURKAN SAĞLIK MERKEZİ\'ne hoş geldiniz', textAlign: TextAlign.center, style: t.textTheme.headlineSmall),
        const SizedBox(height: 10),
        Text(
          'Kişisel sağlık kayıtlarınız, laboratuvar sonuçlarınız, ilaçlarınız, yaşam tarzınız, 3D anatomi eğitimi ve yapay zekâ destekli '
          'değerlendirmeler tek bir merkezde.',
          textAlign: TextAlign.center,
          style: t.textTheme.bodyLarge?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 22),
        const _Feature(icon: Icons.phone_android_rounded, title: 'Verileriniz cihazınızda', text: 'Hesap, bulut veya senkronizasyon yok. Tüm kayıtlar bu cihazdaki yerel veritabanında tutulur.'),
        const _Feature(icon: Icons.auto_awesome_rounded, title: 'Ücretsiz yapay zekâ', text: 'API anahtarı gerekmez. AI kullanmadan önce hangi verinin gönderileceği size sorulur.'),
        const _Feature(icon: Icons.health_and_safety_rounded, title: 'Doktorun yerini tutmaz', text: 'Uygulama teşhis koymaz, reçete yazmaz. Acil durumlarda her zaman 112\'yi arayın.'),
      ]),
    );
  }

  Widget _identity() => _wrap('Sizi tanıyalım', 'Bu bilgiler yalnızca cihazınızda saklanır. Doğum tarihiniz her açılışta giriş için sorulur.', [
        TextFormField(controller: _first, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Ad', prefixIcon: Icon(Icons.person_rounded)), validator: (v) => (v ?? '').trim().isEmpty ? 'Ad gerekli' : null),
        const SizedBox(height: 12),
        TextFormField(controller: _last, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Soyad', prefixIcon: Icon(Icons.badge_rounded)), validator: (v) => (v ?? '').trim().isEmpty ? 'Soyad gerekli' : null),
        const SizedBox(height: 12),
        TextFormField(
          controller: _birth,
          keyboardType: TextInputType.number,
          inputFormatters: [DateMaskFormatter()],
          decoration: const InputDecoration(labelText: 'Doğum tarihi', hintText: 'GG.AA.YYYY', prefixIcon: Icon(Icons.cake_rounded)),
          validator: (v) {
            final d = TrFormat.parseDate(v ?? '');
            if (d == null) return 'GG.AA.YYYY biçiminde geçerli bir tarih girin';
            if (d.isAfter(DateTime.now())) return 'Doğum tarihi gelecekte olamaz';
            if (DateTime.now().year - d.year > 120) return 'Lütfen tarihi kontrol edin';
            return null;
          },
        ),
        const SizedBox(height: 16),
        Text('Cinsiyet', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in ['kadın', 'erkek', 'belirtmek istemiyorum'])
            ChoiceChip(label: Text(s[0].toUpperCase() + s.substring(1)), selected: _sex == s, onSelected: (_) => setState(() => _sex = s)),
        ]),
        const SizedBox(height: 8),
        Text('Cinsiyet; yaşa uygun tarama önerileri ve referans bilgileri için kullanılır.', style: Theme.of(context).textTheme.bodySmall),
      ], form: _forms[1]);

  Widget _body() => _wrap('Vücut ölçüleri ve yaşam tarzı', 'Boş bıraktığınız alanları daha sonra Sağlık Profili\'nden ekleyebilirsiniz.', [
        Row(children: [
          Expanded(child: NumberField(controller: _height, label: 'Boy', unit: 'cm', validator: (v) => v != null && (v < 50 || v > 250) ? '50–250 cm' : null)),
          const SizedBox(width: 12),
          Expanded(child: NumberField(controller: _weight, label: 'Kilo', unit: 'kg', validator: (v) => v != null && (v < 2 || v > 400) ? 'Geçersiz' : null)),
        ]),
        const SizedBox(height: 12),
        NumberField(controller: _waist, label: 'Bel çevresi (isteğe bağlı)', unit: 'cm'),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _blood,
          decoration: const InputDecoration(labelText: 'Kan grubu', prefixIcon: Icon(Icons.bloodtype_rounded)),
          items: [for (final b in bloodTypes) DropdownMenuItem(value: b, child: Text(b))],
          onChanged: (v) => setState(() => _blood = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _activity,
          decoration: const InputDecoration(labelText: 'Fiziksel aktivite düzeyi', prefixIcon: Icon(Icons.directions_walk_rounded)),
          items: [for (final b in activities) DropdownMenuItem(value: b, child: Text(b))],
          onChanged: (v) => setState(() => _activity = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _alcohol,
          decoration: const InputDecoration(labelText: 'Alkol kullanımı', prefixIcon: Icon(Icons.local_bar_rounded)),
          items: [for (final b in ['Kullanmıyorum', 'Nadiren', 'Haftada birkaç kez', 'Her gün']) DropdownMenuItem(value: b, child: Text(b))],
          onChanged: (v) => setState(() => _alcohol = v),
        ),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: _smoker, onChanged: (v) => setState(() => _smoker = v), title: const Text('Sigara / tütün kullanıyorum')),
      ], form: _forms[2]);

  Widget _chips(String title, List<String> options, Set<String> sel) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in options)
            FilterChip(label: Text(o), selected: sel.contains(o), onSelected: (v) => setState(() => v ? sel.add(o) : sel.remove(o))),
        ]),
        const SizedBox(height: 12),
      ]);

  Widget _history() => _wrap('Sağlık geçmişi', 'Seçimler yapay zekâ yanıtlarında (izin verirseniz) ve uyarılarda kullanılır. Yoksa boş geçebilirsiniz.', [
        _chips('Kronik hastalıklar', chronicOptions, _chronic),
        TextFormField(controller: _otherChronic, decoration: const InputDecoration(labelText: 'Diğer kronik durumlar (virgülle ayırın)')),
        const SizedBox(height: 18),
        _chips('Alerjiler', allergyOptions, _allergies),
        TextFormField(controller: _otherAllergy, decoration: const InputDecoration(labelText: 'Diğer alerjiler (virgülle ayırın)')),
        const SizedBox(height: 18),
        TextFormField(controller: _meds, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Düzenli kullandığınız ilaçlar (virgülle ayırın)', helperText: 'Doz ve saatleri sonra İlaç Merkezi\'nden ekleyebilirsiniz.')),
        const SizedBox(height: 18),
        _chips('Ailede görülen hastalıklar (birinci derece yakınlar)', familyOptions, _family),
      ], form: _forms[3]);

  Widget _goalsStep() => _wrap('Sağlık hedefleriniz', 'Sağlık Koçu günlük görevlerinizi bu hedeflere göre hazırlar.', [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in goalOptions) FilterChip(label: Text(g), selected: _goals.contains(g), onSelected: (v) => setState(() => v ? _goals.add(g) : _goals.remove(g))),
        ]),
      ], form: _forms[4]);

  Widget _summary() {
    final t = Theme.of(context);
    return _wrap('Neredeyse hazır', 'Lütfen aşağıdaki bilgilendirmeyi okuyup onaylayın.', [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_first.text} ${_last.text}', style: t.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('Doğum tarihi: ${_birth.text} • ${_sex ?? '—'}'),
          if (_height.text.isNotEmpty || _weight.text.isNotEmpty) Text('Boy: ${_height.text.isEmpty ? '—' : '${_height.text} cm'} • Kilo: ${_weight.text.isEmpty ? '—' : '${_weight.text} kg'}'),
          if (_chronic.isNotEmpty) Text('Kronik: ${_chronic.join(', ')}'),
          if (_allergies.isNotEmpty) Text('Alerji: ${_allergies.join(', ')}'),
          if (_goals.isNotEmpty) Text('Hedefler: ${_goals.join(', ')}'),
        ]),
      ),
      const SizedBox(height: 14),
      const InfoBanner(
        'FURKAN SAĞLIK MERKEZİ bir doktor veya hastane değildir; kesin teşhis koymaz, reçete yazmaz ve ilaç dozunu değiştirmez. '
        'Verileriniz cihazınızda standart (şifrelenmemiş) SQLite veritabanında saklanır; doğum tarihiyle giriş güçlü bir güvenlik önlemi değildir. '
        'Cihazınızı ekran kilidiyle korumanız önerilir.',
        kind: BannerKind.warning,
        title: 'Önemli bilgilendirme',
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _accepted,
        onChanged: (v) => setState(() => _accepted = v ?? false),
        title: const Text('Okudum, anladım ve kabul ediyorum.'),
      ),
    ]);
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title, text;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.turquoise.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: AppColors.turquoise),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(text, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }
}
