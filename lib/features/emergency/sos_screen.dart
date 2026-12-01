import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/db/models.dart';
import '../../core/format/tr_format.dart';
import '../../core/services/location_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import 'contacts_editor.dart';
import 'emergency_card_screen.dart';

enum ActionState { pending, running, ok, failed, userConfirm }

class SosAction {
  SosAction(this.label);
  final String label;
  ActionState state = ActionState.pending;
  String? detail;
  DateTime? at;
}

/// 112 araması: Android'de CALL_PHONE izni ile doğrudan arama; izin yoksa arama ekranı açılır.
class PhoneCaller {
  static const _ch = MethodChannel('furkansaglik/phone');

  /// Sonuç: 'direct' | 'dialer' | 'unsupported' | 'failed'
  static Future<String> call(String number) async {
    if (Platform.isAndroid) {
      final st = await Permission.phone.request();
      if (st.isGranted) {
        try {
          final ok = await _ch.invokeMethod<bool>('call', {'number': number});
          if (ok == true) return 'direct';
        } catch (_) {}
      }
      final ok = await launchUrl(Uri.parse('tel:$number'));
      return ok ? 'dialer' : 'failed';
    }
    try {
      final ok = await launchUrl(Uri.parse('tel:$number'));
      return ok ? 'dialer' : 'unsupported';
    } catch (_) {
      return 'unsupported';
    }
  }
}

/// Ultimate SOS System — gerçek yapılabilenler: 112 araması, konum alma, konum bağlantısı
/// paylaşma ve acil kişilere hazır mesaj. 112'ye otomatik konum gönderimi YAPILMAZ
/// (resmi entegrasyon gerektirir).
class SosScreen extends StatefulWidget {
  const SosScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  LocationResult? _loc;
  bool _locBusy = false;
  List<EmergencyContact> _contacts = [];
  final List<SosAction> _log = [];
  Timer? _countdown;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    final c = await context.repo.contacts();
    if (mounted) setState(() => _contacts = c);
  }

  SosAction _start(String label) {
    final a = SosAction(label)
      ..state = ActionState.running
      ..at = DateTime.now();
    setState(() => _log.insert(0, a));
    return a;
  }

  void _finish(SosAction a, ActionState s, String detail) => setState(() {
        a.state = s;
        a.detail = detail;
      });

  void _start112() {
    HapticFeedback.heavyImpact();
    setState(() => _seconds = 3);
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_seconds <= 1) {
        t.cancel();
        setState(() => _seconds = 0);
        _call112();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  void _cancel112() {
    _countdown?.cancel();
    setState(() => _seconds = 0);
  }

  Future<void> _call112() async {
    final a = _start('112 araması');
    final r = await PhoneCaller.call('112');
    switch (r) {
      case 'direct':
        _finish(a, ActionState.ok, 'Arama başlatıldı.');
      case 'dialer':
        _finish(a, ActionState.userConfirm, 'Arama ekranı 112 ile açıldı — aramak için yeşil tuşa basın.');
      case 'unsupported':
        _finish(a, ActionState.failed, 'Bu cihaz telefon araması yapamıyor. Lütfen bir telefondan 112\'yi arayın.');
      default:
        _finish(a, ActionState.failed, 'Arama başlatılamadı. Lütfen telefonunuzdan 112\'yi tuşlayın.');
    }
  }

  Future<void> _locate() async {
    setState(() => _locBusy = true);
    final a = _start('Konum alma');
    final r = await context.services.location.current();
    setState(() {
      _loc = r;
      _locBusy = false;
    });
    if (r.ok) {
      _finish(a, ActionState.ok, 'Konum alındı (±${r.accuracy?.round() ?? '?'} m, ${TrFormat.time(r.at)}).');
    } else {
      _finish(a, ActionState.failed, r.error ?? 'Konum alınamadı.');
    }
  }

  String _message() {
    final p = context.read<AppState>().profile;
    final b = StringBuffer('ACİL DURUM: ${p?.fullName ?? 'Yakınınız'} yardıma ihtiyaç duyuyor.');
    if (_loc?.ok == true) {
      b.write(' Konumum: ${_loc!.mapsLink} (±${_loc!.accuracy?.round() ?? '?'} m, saat ${TrFormat.time(_loc!.at ?? DateTime.now())}).');
    } else {
      b.write(' Konum bilgisi alınamadı.');
    }
    if (p?.bloodType != null) b.write(' Kan grubu: ${p!.bloodType}.');
    b.write(' Lütfen beni arayın; gerekirse 112\'ye haber verin. (FURKAN SAĞLIK MERKEZİ)');
    return b.toString();
  }

  Future<void> _ensureLocation() async {
    if (_loc?.ok != true) await _locate();
  }

  Future<void> _sms(EmergencyContact c) async {
    await _ensureLocation();
    final a = _start('SMS: ${c.name}');
    final uri = Uri(scheme: 'sms', path: c.phone, queryParameters: {'body': _message()});
    bool ok;
    try {
      ok = await launchUrl(uri);
    } catch (_) {
      ok = false;
    }
    _finish(a, ok ? ActionState.userConfirm : ActionState.failed,
        ok ? 'SMS uygulaması hazır mesajla açıldı. Mesajı göndermek için "Gönder"e basın — gönderim bu uygulama tarafından doğrulanamaz.' : 'SMS uygulaması açılamadı (bu cihazda SMS desteği olmayabilir).');
  }

  Future<void> _whatsapp(EmergencyContact c) async {
    await _ensureLocation();
    final a = _start('WhatsApp: ${c.name}');
    final phone = c.phone.replaceAll('+', '');
    bool ok;
    try {
      ok = await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(_message())}'), mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    _finish(a, ok ? ActionState.userConfirm : ActionState.failed, ok ? 'WhatsApp hazır mesajla açıldı. Gönder\'e basmanız gerekir — gönderim doğrulanamaz.' : 'WhatsApp açılamadı.');
  }

  Future<void> _shareLocation() async {
    await _ensureLocation();
    if (_loc?.ok != true) return;
    final a = _start('Konum bağlantısı paylaşımı');
    try {
      await context.services.files.shareText(_message(), subject: 'Acil durum konumu');
      _finish(a, ActionState.userConfirm, 'Paylaşım menüsü açıldı. Paylaşımı tamamlamak sizin seçiminize bağlıdır.');
    } catch (_) {
      _finish(a, ActionState.failed, 'Paylaşım menüsü açılamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ModuleScaffold(
      title: 'Acil Yardım (SOS)',
      subtitle: 'Ultimate SOS System',
      icon: Icons.sos_rounded,
      color: AppColors.danger,
      actions: [
        IconButton(
          tooltip: 'Acil kişiler',
          icon: const Icon(Icons.contact_emergency_rounded),
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ContactsEditor()));
            _loadContacts();
          },
        ),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 112 butonu
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF991B1B), AppColors.danger]),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [BoxShadow(color: AppColors.danger.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: Column(children: [
            if (_seconds == 0) ...[
              SizedBox(
                width: double.infinity,
                height: 120,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.danger, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                  onPressed: _start112,
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.call_rounded, size: 46),
                    SizedBox(width: 14),
                    Text('112\'Yİ ARA', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              const Text('Tek dokunuş → 3 saniye içinde iptal edilebilir arama', style: TextStyle(color: Colors.white)),
            ] else ...[
              Text('$_seconds', style: const TextStyle(color: Colors.white, fontSize: 72, fontWeight: FontWeight.w900)),
              const Text('saniye içinde 112 aranacak', style: TextStyle(color: Colors.white, fontSize: 16)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white, width: 2), minimumSize: const Size(220, 56)),
                onPressed: _cancel112,
                icon: const Icon(Icons.close_rounded),
                label: const Text('İPTAL', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        ResponsiveGrid(minItemWidth: 200, children: [
          _bigAction(Icons.my_location_rounded, _locBusy ? 'Konum alınıyor…' : 'Konumumu bul', AppColors.info, _locBusy ? null : _locate),
          _bigAction(Icons.share_location_rounded, 'Konumu paylaş', AppColors.turquoise, _shareLocation),
          _bigAction(Icons.medical_information_rounded, 'Acil sağlık kartı', AppColors.purple, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EmergencyCardScreen()))),
        ]),
        if (_loc != null) ...[
          const SizedBox(height: 14),
          if (_loc!.ok)
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: SizedBox(
                    height: 240,
                    child: FlutterMap(
                      options: MapOptions(initialCenter: LatLng(_loc!.lat!, _loc!.lon!), initialZoom: 16),
                      children: [
                        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.furkanbaykal.furkan_saglik'),
                        CircleLayer(circles: [CircleMarker(point: LatLng(_loc!.lat!, _loc!.lon!), radius: (_loc!.accuracy ?? 30).clamp(5, 500), useRadiusInMeter: true, color: AppColors.info.withValues(alpha: 0.18), borderColor: AppColors.info, borderStrokeWidth: 2)]),
                        MarkerLayer(markers: [Marker(point: LatLng(_loc!.lat!, _loc!.lon!), width: 46, height: 46, child: const Icon(Icons.location_on_rounded, color: AppColors.danger, size: 46))]),
                        const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap katkıda bulunanlar')]),
                      ],
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.place_rounded, color: AppColors.danger),
                  title: Text('${_loc!.lat!.toStringAsFixed(6)}, ${_loc!.lon!.toStringAsFixed(6)}'),
                  subtitle: Text('Doğruluk ±${_loc!.accuracy?.round() ?? '?'} m • ${TrFormat.dateTime(_loc!.at)}'),
                  trailing: IconButton(
                    tooltip: 'Kopyala',
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _loc!.mapsLink));
                      toast(context, 'Konum bağlantısı kopyalandı');
                    },
                  ),
                ),
              ]),
            )
          else
            InfoBanner(_loc!.error ?? 'Konum alınamadı', kind: BannerKind.warning, action: 'Konum ayarları', onAction: () => context.services.location.openSettings()),
        ],
        SectionTitle('Acil kişilere bildir', icon: Icons.contact_phone_rounded, action: 'Düzenle', onAction: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ContactsEditor()));
          _loadContacts();
        }),
        if (_contacts.isEmpty)
          InfoBanner('Acil kişi eklenmemiş. Acil durumda konumunuzu hızlıca iletebilmek için en az bir kişi ekleyin.', kind: BannerKind.warning, action: 'Kişi ekle', onAction: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ContactsEditor()));
            _loadContacts();
          })
        else
          for (final c in _contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  CircleAvatar(backgroundColor: AppColors.danger.withValues(alpha: 0.12), child: const Icon(Icons.person_rounded, color: AppColors.danger)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)), Text(c.phone, style: t.textTheme.bodySmall)])),
                  IconButton.filledTonal(tooltip: 'Ara', onPressed: () => launchUrl(Uri.parse('tel:${c.phone}')), icon: const Icon(Icons.call_rounded)),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(tooltip: 'SMS', onPressed: () => _sms(c), icon: const Icon(Icons.sms_rounded)),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(tooltip: 'WhatsApp', onPressed: () => _whatsapp(c), icon: const Icon(Icons.chat_rounded)),
                ]),
              ),
            ),
        if (_log.isNotEmpty) ...[
          const SectionTitle('İşlem durumu', icon: Icons.fact_check_rounded),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final a in _log)
                ListTile(
                  leading: switch (a.state) {
                    ActionState.running => const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
                    ActionState.ok => const Icon(Icons.check_circle_rounded, color: AppColors.success),
                    ActionState.failed => const Icon(Icons.error_rounded, color: AppColors.danger),
                    ActionState.userConfirm => const Icon(Icons.touch_app_rounded, color: AppColors.warning),
                    _ => const Icon(Icons.radio_button_unchecked),
                  },
                  title: Text(a.label),
                  subtitle: Text('${a.detail ?? 'İşleniyor…'}${a.at != null ? ' • ${TrFormat.time(a.at)}' : ''}'),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        const InfoBanner(
          '• 112 araması için telefon hattı gerekir; Windows bilgisayarlarda doğrudan arama yapılamaz.\n'
          '• Konum için konum izni ve açık konum servisi, harita için internet gerekir.\n'
          '• Bu uygulama 112\'ye otomatik konum GÖNDERMEZ (resmî entegrasyon yoktur). 112 görevlisine konumunuzu sözlü iletebilir veya bağlantıyı yakınlarınızla paylaşabilirsiniz.\n'
          '• SMS/WhatsApp mesajları sizin onayınızla gönderilir; gönderildiği uygulama tarafından doğrulanamaz.',
          title: 'Gereksinimler ve sınırlamalar',
        ),
      ]),
    );
  }

  Widget _bigAction(IconData icon, String label, Color color, VoidCallback? onTap) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        child: Column(children: [
          Icon(icon, color: color, size: 36),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ]),
      );
}
