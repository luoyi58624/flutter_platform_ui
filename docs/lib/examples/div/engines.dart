import 'package:core_widgets/cores.dart' show Div, RenderDiv, StyleEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useRef, useState;

import '../host.dart' show BoxLabel, InputBox;

/// Standalone rendering.
@Preview(name: 'Standalone rendering', group: 'Div', size: .new(640, 156))
Widget divEngines() => const Div(
  event: .new(behavior: .deferToChild),
  child: EnginesExample(),
);

/// Pass the same resolved style to Flutter and RenderDiv.
class EnginesExample extends HookWidget {
  const EnginesExample({super.key});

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

  @override
  Widget build(BuildContext context) {
    // #region engine
    final selected = useState(false);
    final cache = useRef<StyleEngin?>(null);
    cache.value?.update(context, rule);
    final engine = cache.value ??= .new(context, rule);
    final render = useMemoized(() => _Bar(engine), [engine]);

    void toggle() {
      // Push the snapshot now; Flutter rebuilds on the next frame.
      engine.selected = !engine.selected;
      selected.value = engine.selected;
    }
    // #endregion engine

    // #region resolve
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
        event: .new(onTap: (_) => toggle()),
        child: SizedBox(
          width: 212,
          child: Column(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              BoxLabel(
                selected.value ? 'Tap to reset' : 'Tap to select',
                style: label,
                semantics: .new(
                  button: true,
                  selected: selected.value,
                  onTap: toggle,
                ),
              ),
              row('Flutter', flutter),
              row('RenderDiv', render),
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
