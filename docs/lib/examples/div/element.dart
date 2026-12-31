import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useListenable, useState;

/// Read a live node.
@Preview(name: 'Read a live node', group: 'Div', size: .new(640, 120))
Widget divElement() => const ElementExample();

/// Read each animation frame in the label, not the parent.
class ElementExample extends HookWidget {
  const ElementExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final expanded = useState(false);

    return Center(
      child: Div(
        selected: expanded.value,
        style: .new(
          width: 144,
          height: 48,
          alignment: .center,
          borderRadius: .circular(12),
          bgColor: const .new(0xff2454a6),
          onSelected: const .new(width: 216, bgColor: .new(0xff087568)),
          transition: const [
            .field(.width, .new(milliseconds: 600), Curves.linear),
          ],
        ),
        event: .new(onTap: (_) => expanded.value = !expanded.value),
        child: const FrameWidth(),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Only the readout listens to every animation frame.
class const FrameWidth({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // This context is below the target Div.
    final node = Div.of(context).element;
    useListenable(node.styleChanges);
    // For percentages or auto, read boxSize after layout.
    final current = node.currentStyle.box.width!.pxPart.round();
    final target = node.targetStyle.box.width!.pxPart.round();
    return Text(
      '$current → $target',
      style: const .new(fontSize: 14, color: .new(0xffffffff)),
    );
  }
}
// #endregion implementation
