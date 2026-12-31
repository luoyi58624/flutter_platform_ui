import 'package:core_widgets/cores.dart' show Div, Popup;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import 'start.dart' show CoreExample;

/// Pointer coordinates.
@Preview(name: 'Pointer coordinates', group: 'Popup', size: .new(640, 286))
Widget popupPointer() => const CoreExample(child: PointerExample());

/// Read the position from the active panel.
class const PointerExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return Popup.pointer(
      triggers: const {.click, .rightClick, .longPress},
      offset: const .new(6, 6),
      viewportPadding: const .all(8),
      transition: const .expand(),
      builder: (panel) {
        final point = Popup.watch(panel)!.position!;
        return PointerLabel(point: point);
      },
      child: const PointerArea(label: 'Click or right-click here'),
    );
    // #endregion usage
  }
}

// #region implementation
/// Show the current popup position and tap to close.
class const PointerLabel({super.key, required final Offset point})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      bgColor: const .new(0xff243464),
      color: const .new(0xffffffff),
      padding: const .all(10),
      borderRadius: .circular(8),
    ),
    event: .new(onTap: (_) => Popup.of(context).close()),
    child: 'x ${point.dx.round()} · y ${point.dy.round()}',
  );
}

/// Reserve an area for testing pointer placement.
class const PointerArea({super.key, required final String label})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      width: '100%',
      height: 180,
      alignment: .center,
      bgColor: .new(0xffedf1ff),
      color: .new(0xff314372),
    ),
    child: label,
  );
}
// #endregion implementation
