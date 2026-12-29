import 'package:core_widgets/cores.dart' show RenderDiv, StyleEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../host.dart' show BoxLabel, InputBox;

/// Pass the same resolved style to Flutter and RenderDiv.
class EnginesExample extends StatefulWidget {
  const EnginesExample({super.key});

  @override
  State<EnginesExample> createState() => _EnginesExampleState();
}

class _EnginesExampleState extends State<EnginesExample> {
  // #region rule
  static const rule = Style(
    width: 64,
    height: 10,
    bgColor: .new(0xff5664ad),
    onSelected: .new(width: 128, height: 14, bgColor: .new(0xff087565)),
  );
  // #endregion rule
  static const label = Style(
    fontSize: 13,
    lineHeight: 1.2,
    color: .new(0xff506077),
  );
  // #region engine
  StyleEngin? _engine;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final engine = _engine;
    if (engine == null) {
      _engine = .new(context, rule);
    } else {
      engine.update(context, rule);
    }
  }

  void _toggle() {
    final engine = _engine!;
    // RenderDiv already has the snapshot. Rebuild only the Flutter side.
    setState(() => engine.selected = !engine.selected);
  }
  // #endregion engine

  // This side does not rebuild on selection changes.
  late final _render = _Bar(_engine!);

  @override
  Widget build(BuildContext context) {
    // #region resolve
    final engine = _engine!;
    final selected = engine.selected;
    final value = engine.value;
    // Only fixed logical pixels are used here.
    final flutter = SizedBox(
      width: value.box.width!.pxPart,
      height: value.box.height!.pxPart,
      child: PhysicalModel(color: value.box.bgColor!),
    );
    // #endregion resolve

    Widget row(String name, Widget bar) => Row(
      children: [
        SizedBox(width: 80, child: BoxLabel(name, style: label)),
        bar,
      ],
    );

    return Center(
      child: InputBox(
        event: .new(onTap: (_) => _toggle()),
        child: SizedBox(
          width: 212,
          child: Column(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              BoxLabel(
                selected ? 'Tap to reset' : 'Tap to select',
                style: label,
                semantics: .new(
                  button: true,
                  selected: selected,
                  onTap: _toggle,
                ),
              ),
              row('Flutter', flutter),
              row('RenderDiv', _render),
            ],
          ),
        ),
      ),
    );
  }
}

// #region render
/// Bind once and send snapshots to the render object.
class _Bar extends LeafRenderObjectWidget {
  const _Bar(this.engine);

  final StyleEngin engine;

  @override
  RenderDiv createRenderObject(BuildContext context) {
    final box = RenderDiv.resolved(engine.value);
    engine.onChanged = box.applyStyle;
    return box;
  }

  @override
  void didUnmountRenderObject(RenderDiv renderObject) {
    engine.onChanged = null;
  }
}
// #endregion render
