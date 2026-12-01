import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import 'contacts_editor.dart';

/// Acil sağlık kartı — kilit ekranından da (isteğe bağlı) salt okunur açılabilir.
class EmergencyCardScreen extends StatefulWidget {
  const EmergencyCardScreen({super.key, this.readOnly = false});
  final bool readOnly;
  @override
  State<EmergencyCardScreen> createState() => _EmergencyCardScreenState();
}

class _EmergencyCardScreenState extends State<EmergencyCardScreen> {
  List<Condition> _conds = [];
  List<Medication> _meds = [];
  List<EmergencyContact> _contacts = [];
  String? _note;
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
    final r = context.repo;
    final c = await r.conditions();
    final m = await r.medications(activeOnly: true);
    final k = await r.contacts();
    final n = await r.getSetting('emergency_note');
    if (mounted) {
      setState(() {
      _conds = c;
      _meds = m;
      _contacts = k;
      _note = n;
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppState>().profile;
    final t = Theme.of(context);
    final allergies = _conds.where((c) => c.kind == 'alerji').toList();
    final chronic = _conds.where((c) => c.kind == 'kronik' && c.active).toList();
    Widget block(String title, IconData icon, Color color, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            borderColor: color.withValues(alpha: 0.5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(icon, color: color), const SizedBox(width: 8), Text(title, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: color))]),
              const SizedBox(height: 8),
              ...children,
            ]),
          ),
        );
    final big = t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800);
    return ModuleScaffold(
      title: 'Acil Sağlık Kartı',
      subtitle: widget.readOnly ? 'Salt okunur görünüm' : 'Acil durumda sağlık ekibine gösterin',
      icon: Icons.medical_information_rounded,
      color: AppColors.danger,
      actions: [
        if (!widget.readOnly)
          IconButton(
            tooltip: 'Not düzenle',
            icon: const Icon(Icons.edit_note_rounded),
            onPressed: () async {
              final c = TextEditingController(text: _note);
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Acil durum notu'),
                  content: TextField(controller: c, minLines: 3, maxLines: 6, decoration: const InputDecoration(hintText: 'Ör. kalp pili var, insülin kullanıyor, organ bağışçısı…')),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet'))],
                ),
              );
              if (ok == true) {
                await context.repo.setSetting('emergency_note', c.text.trim().isEmpty ? null : c.text.trim());
                _load();
              }
            },
          ),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFB91C1C), AppColors.danger]), borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            const Icon(Icons.emergency_rounded, color: Colors.white, size: 44),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p?.fullName ?? '—', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                Text(p == null ? '' : 'Doğum: ${TrFormat.date(p.birthDate)} • ${p.age} yaş${p.sex != null ? ' • ${p.sex}' : ''}', style: const TextStyle(color: Colors.white, fontSize: 15)),
              ]),
            ),
            Column(children: [
              const Text('KAN GRUBU', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
              Text(p?.bloodType ?? '?', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        block('Alerjiler', Icons.warning_amber_rounded, AppColors.danger, [
          if (allergies.isEmpty) const Text('Bilinen alerji kaydı yok.'),
          for (final a in allergies) Text('• ${a.name}${a.severity != null ? ' (${a.severity})' : ''}${a.detail != null ? ' — ${a.detail}' : ''}', style: big),
        ]),
        block('Kronik hastalıklar', Icons.monitor_heart_rounded, AppColors.orange, [
          if (chronic.isEmpty) const Text('Kayıt yok.'),
          for (final c in chronic) Text('• ${c.name}', style: big),
        ]),
        block('Kullandığı ilaçlar', Icons.medication_rounded, AppColors.info, [
          if (_meds.isEmpty) const Text('Kayıt yok.'),
          for (final m in _meds) Text('• ${m.name}${m.strength != null ? ' ${m.strength}' : ''}${m.doseText != null ? ' — ${m.doseText}' : ''}', style: t.textTheme.titleMedium),
        ]),
        if (_note != null) block('Önemli not', Icons.sticky_note_2_rounded, AppColors.purple, [Text(_note!, style: t.textTheme.titleMedium)]),
        block('Acil durumda aranacak kişiler', Icons.contact_phone_rounded, AppColors.success, [
          if (_contacts.isEmpty) const Text('Acil kişi eklenmemiş.'),
          for (final c in _contacts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${c.relation ?? ''} ${c.phone}'),
              trailing: IconButton.filled(style: IconButton.styleFrom(backgroundColor: AppColors.success), icon: const Icon(Icons.call_rounded), onPressed: () => launchUrl(Uri.parse('tel:${c.phone}'))),
            ),
          if (!widget.readOnly)
            TextButton.icon(onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ContactsEditor()));
              _load();
            }, icon: const Icon(Icons.edit_rounded), label: const Text('Acil kişileri düzenle')),
        ]),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size.fromHeight(60)),
          onPressed: () => launchUrl(Uri.parse('tel:112')),
          icon: const Icon(Icons.call_rounded, size: 28),
          label: const Text('112 ACİL ÇAĞRI', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        ),
        const DisclaimerText(text: 'Bilgiler kullanıcının kendi girdiği kayıtlardır; doğruluğu sağlık ekibince teyit edilmelidir.'),
      ]),
    );
  }
}
