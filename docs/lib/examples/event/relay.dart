import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 内层最多用掉 100 个逻辑像素，剩余位移继续交给外层。
class RelayExample extends StatefulWidget {
  const RelayExample({super.key});

  @override
  State<RelayExample> createState() => _RelayExampleState();
}

class _RelayExampleState extends State<RelayExample> {
  double inner = 0, outer = 0;

  double advance(DragEventDetails e, double value) {
    final wanted = e.remainingPrimaryDelta(.horizontal).clamp(-value, 100 - value);
    return value + e.consumePrimaryDelta(.horizontal, wanted);
  }

  Widget meter(String title, double value, Color color) => Row(
    mainAxisSize: .min,
    children: [
      Div(style: const .new(width: 48), child: title),
      SizedBox(
        width: 100,
        child: Div(
          style: const .new(
            bgColor: .new(0x16000000),
            alignment: .centerLeft,
          ),
          child: Div(
            style: .new(width: value, height: 8, bgColor: color),
          ),
        ),
      ),
      Div(
        style: const .new(width: 42, textAlign: .end),
        child: value.round(),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      event: .new(
        onHorizontalDragUpdate: (e) =>
            setState(() => outer = advance(e, outer)),
      ),
      child: Div(
        event: .new(
          cursor: SystemMouseCursors.resizeLeftRight,
          onHorizontalDragUpdate: (e) =>
              setState(() => inner = advance(e, inner)),
        ),
        style: .new(
          padding: const .all(18),
          bgColor: const .new(0xfff0f2f7),
          color: const .new(0xff303c58),
          borderRadius: .circular(16),
        ),
        child: Column(
          mainAxisSize: .min,
          children: [
            const Div(child: '←   在这里水平拖动   →'),
            const SizedBox(height: 16),
            meter('内层', inner, const .new(0xff087568)),
            const SizedBox(height: 8),
            meter('外层', outer, const .new(0xff6952c4)),
          ],
        ),
      ),
    ),
  );
}
