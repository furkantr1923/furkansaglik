import 'package:flutter/material.dart';

import '../../core/format/tr_format.dart';
import '../../core/widgets/ui.dart';
import '../../data/specialties.dart';
import '../registry.dart';
import '../search/search_screen.dart';

/// Tüm modüller — sabit kategori düzeni, akıllı arama ve hızlı erişim.
class ModulesScreen extends StatefulWidget {
  const ModulesScreen({super.key});
  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final q = TrFormat.fold(_q);
    final filtered = q.isEmpty
        ? null
        : ModuleRegistry.modules.where((m) => TrFormat.fold('${m.title} ${m.subtitle} ${m.keywords.join(' ')}').contains(q)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Modüller'),
        actions: [
          IconButton(
            tooltip: 'Tüm kayıtlarda ara',
            icon: const Icon(Icons.manage_search_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Modül ara (ör. tansiyon, tahlil, uyku, anatomi)'),
            ),
            const SizedBox(height: 8),
            if (filtered != null) ...[
              SectionTitle('${filtered.length} sonuç'),
              if (filtered.isEmpty) const EmptyState(icon: Icons.search_off_rounded, title: 'Eşleşen modül bulunamadı', message: 'Farklı bir kelime deneyin veya kayıtlarda arayın.'),
              ResponsiveGrid(minItemWidth: 300, children: [for (final m in filtered) ModuleTile(m)]),
            ] else
              for (final c in ModuleRegistry.categories) ...[
                SectionTitle(c.title, icon: c.icon, action: 'Tümü', onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryScreen(category: c)))),
                if (c.key == 'specialty')
                  for (final g in Specialties.groups) ...[
                    Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 8), child: Text(g, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant))),
                    ResponsiveGrid(minItemWidth: 300, children: [for (final m in ModuleRegistry.inCategory('specialty').where((m) => m.group == g)) ModuleTile(m)]),
                    const SizedBox(height: 10),
                  ]
                else
                  ResponsiveGrid(minItemWidth: 300, children: [for (final m in ModuleRegistry.inCategory(c.key)) ModuleTile(m)]),
              ],
          ]),
        ),
      ),
    );
  }
}

class ModuleTile extends StatelessWidget {
  const ModuleTile(this.m, {super.key});
  final ModuleDef m;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = ModuleRegistry.colorOf(m);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: m.builder)),
      child: Row(children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0.08)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(m.icon, color: c, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(m.subtitle, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: t.colorScheme.onSurfaceVariant),
      ]),
    );
  }
}

class CategoryScreen extends StatelessWidget {
  const CategoryScreen({super.key, required this.category});
  final ModuleCategory category;
  @override
  Widget build(BuildContext context) {
    final mods = ModuleRegistry.inCategory(category.key);
    return ModuleScaffold(
      title: category.title,
      icon: category.icon,
      color: category.color,
      body: ResponsiveGrid(minItemWidth: 300, children: [for (final m in mods) ModuleTile(m)]),
    );
  }
}
