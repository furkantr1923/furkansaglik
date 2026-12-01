import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ai/ai_service.dart';
import '../../core/services/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/ui.dart';
import '../startup/startup_flow.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<ProviderStatus>? _status;
  bool _testing = false;
  late final _proxy = TextEditingController(text: context.read<AppState>().aiProxyOverride);

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _status = null;
    });
    final r = await context.services.ai.diagnose();
    if (mounted) {
      setState(() {
      _status = r;
      _testing = false;
    });
    }
  }

  Future<void> _wipe() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_forever_rounded, color: AppColors.danger, size: 40),
        title: const Text('Tüm kişisel veriler silinsin mi?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Profil, ölçümler, tahliller, ilaçlar, belgeler, fotoğraflar, AI sohbetleri ve tüm ayarlar bu cihazdan KALICI olarak silinir. '
              'Yedekleme sistemi olmadığından geri alınamaz.'),
          const SizedBox(height: 12),
          const Text('Onaylamak için SİL yazın:', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: c, autofocus: true),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, c.text.trim().toUpperCase() == 'SİL' || c.text.trim().toUpperCase() == 'SIL'),
            child: const Text('Kalıcı olarak sil'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final s = context.services;
    await s.notifications.cancelAll();
    await s.state.wipeAllData();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const PostStartupRouter()), (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final s = context.services;
    final t = Theme.of(context);
    return ModuleScaffold(
      title: 'Ayarlar',
      icon: Icons.settings_rounded,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionTitle('Görünüm ve erişilebilirlik', icon: Icons.palette_rounded),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Tema', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Sistem'), icon: Icon(Icons.brightness_auto_rounded)),
                ButtonSegment(value: ThemeMode.light, label: Text('Açık'), icon: Icon(Icons.light_mode_rounded)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Koyu'), icon: Icon(Icons.dark_mode_rounded)),
              ],
              selected: {st.themeMode},
              onSelectionChanged: (v) => st.setTheme(v.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: st.elderlyMode,
              onChanged: st.setElderly,
              secondary: const Icon(Icons.elderly_rounded, size: 32),
              title: const Text('Yaşlı kullanıcı modu'),
              subtitle: const Text('Büyük yazı ve butonlar, yüksek kontrast, sade ana ekran'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: st.emergencyCardOnLock,
              onChanged: st.setEmergencyOnLock,
              secondary: const Icon(Icons.medical_information_rounded, color: AppColors.danger),
              title: const Text('Giriş ekranında acil sağlık kartı'),
              subtitle: const Text('Acil durumda kartınız doğum tarihi girilmeden görüntülenebilir'),
            ),
          ]),
        ),
        const SectionTitle('Yapay zekâ', icon: Icons.auto_awesome_rounded),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: st.aiConsent,
              onChanged: (v) => st.setAiConsent(v),
              title: const Text('AI veri aktarımı onayı'),
              subtitle: const Text('Kapatırsanız AI özellikleri kullanılmadan önce tekrar onay istenir'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: st.aiShareHistory,
              onChanged: st.setAiShareHistory,
              title: const Text('Sağlık geçmişimi yanıtlarda dikkate al'),
              subtitle: const Text('Kronik hastalık, alerji ve ilaç adları gönderilir (ad, soyad, doğum tarihi asla gönderilmez)'),
            ),
            const Divider(height: 24),
            Text('Sağlayıcılar', style: t.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              '1) Furkan AI sunucusu (Cloudflare Worker → Gemini → Groq): ${s.remote.proxyUrl ?? st.aiProxyOverride ?? 'adres yapılandırılmamış'}\n'
              '2) Pollinations anonim yedek (yalnızca metin, ~15 sn\'de 1 istek)\n'
              'Uygulama içinde API anahtarı yoktur; ücretli servise otomatik geçiş yapılmaz.',
              style: t.textTheme.bodySmall,
            ),
            if (s.remote.notice != null) Padding(padding: const EdgeInsets.only(top: 8), child: InfoBanner(s.remote.notice!)),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _testing ? null : _test, icon: const Icon(Icons.network_check_rounded), label: Text(_testing ? 'Test ediliyor…' : 'Bağlantıyı test et')),
            if (_status != null)
              for (final p in _status!)
                ListTile(
                  dense: true,
                  leading: Icon(p.ok ? Icons.check_circle_rounded : Icons.cancel_rounded, color: p.ok ? AppColors.success : AppColors.danger),
                  title: Text(p.label),
                  subtitle: Text(p.detail),
                ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Gelişmiş: AI sunucu adresi'),
              children: [
                Text('Varsayılan adres GitHub deposundaki config/ai_config.json dosyasından otomatik okunur. Yalnızca kendi Cloudflare Worker adresinizi elle girmek isterseniz kullanın (https://… .workers.dev).',
                    style: t.textTheme.bodySmall),
                const SizedBox(height: 8),
                TextField(controller: _proxy, decoration: const InputDecoration(hintText: 'https://furkan-ai.ornek.workers.dev')),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: () async {
                      final v = _proxy.text.trim();
                      if (v.isNotEmpty && !v.startsWith('https://')) {
                        toast(context, 'Adres https:// ile başlamalı', error: true);
                        return;
                      }
                      await st.setAiProxyOverride(v);
                      toast(context, 'Kaydedildi');
                    },
                    child: const Text('Kaydet'),
                  ),
                ),
              ],
            ),
          ]),
        ),
        const SectionTitle('Bildirimler', icon: Icons.notifications_rounded),
        AppCard(
          child: Row(children: [
            const Expanded(child: Text('İlaç hatırlatmaları için bildirim izni gerekir. Test bildirimi göndererek kontrol edebilirsiniz.')),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: () async {
                await s.notifications.requestPermission();
                await s.notifications.showNow('FURKAN SAĞLIK MERKEZİ', 'Test bildirimi — bildirimler çalışıyor.');
                if (s.notifications.lastError != null && mounted) toast(context, s.notifications.lastError!, error: true);
              },
              child: const Text('Test et'),
            ),
          ]),
        ),
        const SectionTitle('Gizlilik ve güvenlik', icon: Icons.shield_rounded),
        const InfoBanner(
          '• Tüm sağlık verileriniz yalnızca bu cihazdaki yerel SQLite veritabanında saklanır; hesap, bulut senkronizasyonu ve yedekleme yoktur.\n'
          '• Proje kararı gereği veritabanı şifrelenmez. Cihazınıza fiziksel veya yönetici erişimi olan biri verileri okuyabilir.\n'
          '• Doğum tarihiyle giriş, güçlü bir kimlik doğrulama yöntemi değildir. Cihazınızı ekran kilidiyle koruyun.\n'
          '• Hata günlüklerine sağlık verisi yazılmaz.',
          kind: BannerKind.warning,
          title: 'Güvenlik sınırlamaları',
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size.fromHeight(52)),
          onPressed: _wipe,
          icon: const Icon(Icons.delete_forever_rounded),
          label: const Text('Tüm kişisel verilerimi sil'),
        ),
        const SectionTitle('Hakkında', icon: Icons.info_rounded),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const BrandWordmark(),
            const SizedBox(height: 12),
            const Text('Sürüm 1.0.0 • Geliştirici: Furkan Baykal'),
            const SizedBox(height: 8),
            Text(
              'Açık kaynak bileşenler ve içerik lisansları:\n'
              '• 3D anatomi modelleri: BodyParts3D © DBCLS — CC BY-SA 2.1 Japonya\n'
              '• Harita: © OpenStreetMap katkıda bulunanlar (ODbL)\n'
              '• Yazı tipi: Inter — SIL Open Font License 1.1\n'
              '• İlaç etiketleri: U.S. FDA openFDA (kamu malı)\n'
              '• Uygulama: Flutter ve açık kaynak paketler (lisansları aşağıda)',
              style: t.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: () => showLicensePage(context: context, applicationName: 'FURKAN SAĞLIK MERKEZİ', applicationVersion: '1.0.0', applicationLegalese: '© 2026 Furkan Baykal'), child: const Text('Açık kaynak lisansları')),
          ]),
        ),
        const DisclaimerText(text: 'FURKAN SAĞLIK MERKEZİ bir doktor veya hastane değildir; teşhis koymaz, reçete yazmaz. Acil durumlarda 112\'yi arayın.'),
      ]),
    );
  }
}
