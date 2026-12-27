import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 内层最多用掉 100 个逻辑像素，剩余位移继续交给外层。
class RelayExample extends StatefulWidget {
  const RelayExample({super.key});

  @override
  State<RelayExample> createState() => _RelayExampleState();
}

class _RelayExampleState extends State<RelayExample> {
  double inner = 0, outer = 0;

  double advance(DragEventDetails e, double value) {
    const axis = Axis.horizontal;
    final wanted = e.remainingPrimaryDelta(axis).clamp(-value, 100 - value);
    return value + e.consumePrimaryDelta(axis, wanted);
  }

  Widget meter(String title, double value, Color color) => Row(
    mainAxisSize: .min,
    children: [
      Div(style: const Style(width: 48), child: title),
      SizedBox(
        width: 100,
        child: Div(
          style: const Style(
            bgColor: Color(0x16000000),
            alignment: Alignment.centerLeft,
          ),
          child: Div(
            style: Style(width: value, height: 8, bgColor: color),
          ),
        ),
      ),
      Div(
        style: const Style(width: 42, textAlign: .end),
        child: value.round(),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      event: Event(
        onHorizontalDragUpdate: (e) =>
            setState(() => outer = advance(e, outer)),
      ),
      child: Div(
        event: Event(
          cursor: SystemMouseCursors.resizeLeftRight,
          onHorizontalDragUpdate: (e) =>
              setState(() => inner = advance(e, inner)),
        ),
        style: Style(
          padding: const EdgeInsets.all(18),
          bgColor: const Color(0xfff0f2f7),
          color: const Color(0xff303c58),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: .min,
          children: [
            const Div(child: '←   在这里水平拖动   →'),
            const SizedBox(height: 16),
            meter('内层', inner, const Color(0xff087568)),
            const SizedBox(height: 8),
            meter('外层', outer, const Color(0xff6952c4)),
          ],
        ),
      ),
    ),
  );
}
