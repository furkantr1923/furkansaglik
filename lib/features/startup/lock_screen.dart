import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format/tr_format.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../emergency/emergency_card_screen.dart';

/// Her açılışta yalnızca doğum tarihi sorulur (proje gereksinimi).
/// Not: Bu, güçlü bir kimlik doğrulama yöntemi değildir — docs/GUVENLIK.md.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.next});
  final Widget next;
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> with SingleTickerProviderStateMixin {
  final _c = TextEditingController();
  String? _error;
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void dispose() {
    _shake.dispose();
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final st = context.read<AppState>();
    final d = TrFormat.parseDate(_c.text);
    if (d == null) {
      setState(() => _error = 'Tarihi GG.AA.YYYY biçiminde girin (ör. 05.03.1998).');
      _shake.forward(from: 0);
      return;
    }
    if (!st.verifyBirthDate(d)) {
      setState(() => _error = 'Doğum tarihi eşleşmedi. Lütfen tekrar deneyin.');
      _shake.forward(from: 0);
      HapticFeedback.mediumImpact();
      return;
    }
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 550),
      pageBuilder: (_, a, _) => FadeTransition(opacity: a, child: widget.next),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final name = st.profile?.firstName ?? '';
    return Scaffold(
      body: PulseBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(children: [
                  const BrandLogo(size: 88, glow: 0.6),
                  const SizedBox(height: 22),
                  Text('Tekrar hoş geldiniz${name.isEmpty ? '' : ', $name'}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('Devam etmek için doğum tarihinizi girin.', style: TextStyle(color: Colors.white.withValues(alpha: 0.75))),
                  const SizedBox(height: 26),
                  AnimatedBuilder(
                    animation: _shake,
                    builder: (c, child) => Transform.translate(offset: Offset(12 * (1 - _shake.value) * _wobble(_shake.value), 0), child: child),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                      child: Column(children: [
                        TextField(
                          controller: _c,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 4, color: AppColors.navy),
                          inputFormatters: [DateMaskFormatter()],
                          decoration: InputDecoration(
                            hintText: 'GG.AA.YYYY',
                            errorText: _error,
                            errorMaxLines: 2,
                            fillColor: const Color(0xFFF1F5FA),
                            hintStyle: const TextStyle(color: Colors.black26, letterSpacing: 4),
                          ),
                          onSubmitted: (_) => _submit(),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: AppColors.navy2),
                          onPressed: _submit,
                          icon: const Icon(Icons.lock_open_rounded),
                          label: const Text('Giriş yap'),
                        ),
                      ]),
                    ),
                  ),
                  if (st.emergencyCardOnLock) ...[
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38), minimumSize: const Size.fromHeight(50)),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EmergencyCardScreen(readOnly: true))),
                      icon: const Icon(Icons.medical_information_rounded, color: AppColors.danger),
                      label: const Text('Acil Sağlık Kartı'),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _wobble(double t) => (t * 6 * 3.14159).remainder(6.28318) < 3.14159 ? 1 : -1;
}

/// "05031998" → "05.03.1998" otomatik nokta ekler.
class DateMaskFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final d = digits.length > 8 ? digits.substring(0, 8) : digits;
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      b.write(d[i]);
      if ((i == 1 || i == 3) && i != d.length - 1) b.write('.');
    }
    final s = b.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}
