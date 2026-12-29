import 'package:core_widgets/cores.dart' show Div, Popup;
import 'package:core_widgets/flutter_widgets.dart';

/// Read the position from the active panel.
class const PointerExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Popup.pointer(
    triggers: const {.click, .rightClick, .longPress},
    offset: const .new(6, 6),
    viewportPadding: const .all(8),
    transition: const .expand(),
    builder: (panel) {
      final point = Popup.watch(panel)!.position!;
      return Div(
        style: .new(
          bgColor: const .new(0xff243464),
          color: const .new(0xffffffff),
          padding: const .all(10),
          borderRadius: .circular(8),
        ),
        event: .new(onTap: (_) => Popup.of(panel).close()),
        child: 'x ${point.dx.round()} · y ${point.dy.round()}',
      );
    },
    child: const Div(
      style: .new(
        width: '100%',
        height: 180,
        alignment: .center,
        bgColor: .new(0xffedf1ff),
        color: .new(0xff314372),
      ),
      child: 'Click or right-click here',
    ),
  );
}
