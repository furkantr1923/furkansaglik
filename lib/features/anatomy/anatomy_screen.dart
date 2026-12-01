import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_widgets.dart';
import '../../core/widgets/ui.dart';
import '../../data/anatomy_info.dart';
import 'anatomy_viewer.dart';
import 'engine/renderer.dart';
import 'engine/scene3d.dart';

/// Ultimate 3D Anatomy — lisanslı BodyParts3D modelleri, katmanlı inceleme, dokunarak yapı tanıma.
class AnatomyScreen extends StatefulWidget {
  const AnatomyScreen({super.key, this.initial = 'iskelet'});
  final String initial;
  @override
  State<AnatomyScreen> createState() => _AnatomyScreenState();
}

class _AnatomyScreenState extends State<AnatomyScreen> {
  late String _sys = widget.initial;
  final _view = ViewController();
  Part3D? _sel;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _switch(String k) {
    setState(() {
      _sys = k;
      _sel = null;
    });
    _view.update(() {
      _view.hidden.clear();
      _view.highlighted = null;
      _view.xray = 0;
    });
    _view.reset();
  }

  @override
  Widget build(BuildContext context) {
    final sys = AnatomyInfo.systems.firstWhere((s) => s.key == _sys);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final t = Theme.of(context);
    final selector = SizedBox(
      height: 46,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        for (final s in AnatomyInfo.systems)
          Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(s.title), selected: s.key == _sys, onSelected: (_) => _switch(s.key))),
      ]),
    );
    final viewer = SceneLoader(
      name: _sys,
      builder: (c, scene) => Stack(children: [
        Positioned.fill(
          child: AnatomyViewer(
            scene: scene,
            controller: _view,
            onSelect: (p) {
              setState(() => _sel = p);
              _view.update(() => _view.highlighted = p?.name);
            },
          ),
        ),
        Positioned(right: 10, top: 10, child: ViewerControls(controller: _view)),
        Positioned(
          left: 12,
          bottom: 12,
          right: 70,
          child: _sel == null
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)),
                  child: const Text('Döndürmek için sürükleyin • iki parmak/tekerlek ile yakınlaştırın • bir yapıya dokunun', style: TextStyle(color: Colors.white70, fontSize: 12)),
                )
              : Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.turquoise)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Expanded(child: Text(_sel!.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16))),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () {
                          setState(() => _sel = null);
                          _view.update(() => _view.highlighted = null);
                        },
                      ),
                    ]),
                    Text(AnatomyInfo.describe(_sel!.name), style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, children: [
                      ActionChip(
                        label: Text(_view.focusHighlight ? 'Tümünü göster' : 'Odaklan'),
                        onPressed: () => _view.update(() => _view.focusHighlight = !_view.focusHighlight),
                      ),
                      ActionChip(label: const Text('Gizle'), onPressed: () {
                        _view.update(() {
                          _view.hidden.add(_sel!.name);
                          _view.highlighted = null;
                        });
                        setState(() => _sel = null);
                      }),
                      ActionChip(avatar: const Icon(Icons.auto_awesome_rounded, size: 16), label: const Text('AI\'ye sor'), onPressed: () => showAskAi(context, module: '3D Anatomi', initial: '${_sel!.name} yapısını ve işlevini anlaşılır şekilde açıklar mısın?')),
                    ]),
                  ]),
                ),
        ),
      ]),
    );
    final layers = SceneLoader(
      name: _sys,
      builder: (c, scene) => AnimatedBuilder(
        animation: _view,
        builder: (c, _) => ListView(padding: const EdgeInsets.all(12), children: [
          Text(sys.title, style: t.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(sys.description, style: t.textTheme.bodySmall),
          const SizedBox(height: 10),
          Text('Katmanlar', style: t.textTheme.titleSmall),
          for (final g in scene.groupNames)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: !_view.hidden.contains(g),
              onChanged: (v) => _view.update(() => v == true ? _view.hidden.remove(g) : _view.hidden.add(g)),
              title: Text(g, style: const TextStyle(fontSize: 13)),
              secondary: Container(width: 14, height: 14, decoration: BoxDecoration(color: Color(scene.parts.firstWhere((p) => p.name == g).argb | 0xFF000000), shape: BoxShape.circle)),
            ),
          if (scene.parts.any((p) => p.ghost)) ...[
            const SizedBox(height: 6),
            Text('Referans katman saydamlığı', style: t.textTheme.labelMedium),
            Slider(value: _view.ghostOpacity, min: 0, max: 0.6, onChanged: (v) => _view.update(() => _view.ghostOpacity = v)),
          ],
          Text('Röntgen görünümü', style: t.textTheme.labelMedium),
          Slider(value: _view.xray, onChanged: (v) => _view.update(() => _view.xray = v)),
          const SizedBox(height: 6),
          Text('${scene.triangleCount} üçgen • Kaynak: BodyParts3D © DBCLS (CC BY-SA 2.1 JP)', style: t.textTheme.bodySmall),
        ]),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('3D İnsan Anatomisi'),
        actions: [
          if (!wide)
            Builder(builder: (c) => IconButton(tooltip: 'Katmanlar', onPressed: () => Scaffold.of(c).openEndDrawer(), icon: const Icon(Icons.layers_rounded))),
        ],
      ),
      endDrawer: wide ? null : Drawer(width: 320, child: SafeArea(child: layers)),
      body: Column(children: [
        selector,
        const SizedBox(height: 8),
        Expanded(
          child: wide
              ? Row(children: [
                  Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 0, 12), child: ClipRRect(borderRadius: BorderRadius.circular(22), child: viewer))),
                  SizedBox(width: 330, child: layers),
                ])
              : Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: ClipRRect(borderRadius: BorderRadius.circular(22), child: viewer)),
        ),
      ]),
    );
  }
}

class AnatomyMiniCard extends StatelessWidget {
  const AnatomyMiniCard({super.key, required this.scene, required this.title});
  final String scene, title;
  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnatomyScreen(initial: scene))),
        child: Row(children: [const Icon(Icons.view_in_ar_rounded, color: AppColors.pink), const SizedBox(width: 12), Expanded(child: Text('3D: $title')), const Icon(Icons.chevron_right_rounded)]),
      );
}
