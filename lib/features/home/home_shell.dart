import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../ai/ai_chat_screen.dart';
import '../emergency/sos_screen.dart';
import '../profile/profile_screen.dart';
import '../registry.dart';
import '../voice/voice_sheet.dart';
import 'elderly_home.dart';
import 'home_dashboard.dart';
import 'modules_screen.dart';

/// Ana iskelet: mobilde alt gezinme çubuğu, Windows/geniş ekranda kenar çubuğu.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _dest = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Ana Sayfa'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Modüller'),
    (Icons.auto_awesome_outlined, Icons.auto_awesome_rounded, 'Furkan AI'),
    (Icons.sos_outlined, Icons.sos_rounded, 'Acil'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
  ];

  Widget _page(bool elderly) => switch (_tab) {
    0 => elderly ? ElderlyHome(onOpenTab: (i) => setState(() => _tab = i)) : HomeDashboard(onOpenTab: (i) => setState(() => _tab = i)),
    1 => const ModulesScreen(),
    2 => const AiChatScreen(embedded: true),
    3 => const SosScreen(embedded: true),
    _ => const ProfileScreen(embedded: true),
  };

  @override
  Widget build(BuildContext context) {
    final elderly = context.watch<AppState>().elderlyMode;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: KeyedSubtree(key: ValueKey('$_tab-$elderly'), child: _page(elderly)),
    );
    final voiceFab = _tab == 0
        ? FloatingActionButton(
            heroTag: 'voice',
            tooltip: 'Sesli komut',
            backgroundColor: AppColors.turquoise,
            foregroundColor: Colors.white,
            onPressed: () => showVoiceSheet(context),
            child: const Icon(Icons.mic_rounded),
          )
        : null;

    if (!wide) {
      return Scaffold(
        body: body,
        floatingActionButton: voiceFab,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            for (var i = 0; i < _dest.length; i++)
              NavigationDestination(
                icon: Icon(_dest[i].$1, color: i == 3 ? AppColors.danger : null),
                selectedIcon: Icon(_dest[i].$2, color: i == 3 ? AppColors.danger : AppColors.turquoise),
                label: _dest[i].$3,
              ),
          ],
        ),
      );
    }

    final t = Theme.of(context);
    return Scaffold(
      floatingActionButton: voiceFab,
      body: Row(
        children: [
          Container(
            width: 270,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: t.colorScheme.outlineVariant)),
            ),
            child: Material(
              color: t.colorScheme.surface,
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(padding: EdgeInsets.fromLTRB(20, 22, 20, 18), child: BrandWordmark()),
                    for (var i = 0; i < _dest.length; i++)
                      _SideItem(icon: _tab == i ? _dest[i].$2 : _dest[i].$1, label: _dest[i].$3, selected: _tab == i, danger: i == 3, onTap: () => setState(() => _tab = i)),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(22, 18, 22, 6),
                      child: Text('KATEGORİLER', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        children: [
                          for (final c in ModuleRegistry.categories)
                            ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              leading: Icon(c.icon, color: c.color, size: 20),
                              title: Text(c.title, style: const TextStyle(fontSize: 13.5)),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryScreen(category: c))),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: OutlinedButton.icon(onPressed: () => showVoiceSheet(context), icon: const Icon(Icons.mic_rounded), label: const Text('Sesli komut')),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Geliştirici: Furkan Baykal • v1.0.0',
                        textAlign: TextAlign.center,
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({required this.icon, required this.label, required this.selected, required this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final bool selected, danger;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = danger ? AppColors.danger : AppColors.turquoise;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? c.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: selected || danger ? c : null),
                const SizedBox(width: 14),
                Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
