import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

// #region propagation
/// 同一张卡片中，一处允许冒泡，另一处只处理自己的点击。
class PropagationExample extends StatefulWidget {
  const PropagationExample({super.key});

  @override
  State<PropagationExample> createState() => _PropagationExampleState();
}

class _PropagationExampleState extends State<PropagationExample> {
  int outer = 0, inner = 0;

  Widget action(String title) => Div(
    style: Style(
      bgColor: const Color(0xff0b7368),
      color: const Color(0xffffffff),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: BorderRadius.circular(10),
      onTap: const Style(opacity: 0.7),
    ),
    event: Event(cursor: SystemMouseCursors.click, onTap: (_) => setState(() => inner++)),
    child: title,
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: Style(
        padding: const EdgeInsets.all(18),
        bgColor: const Color(0xffe3f5f1),
        color: const Color(0xff134d46),
        borderRadius: BorderRadius.circular(16),
      ),
      event: Event(onTap: (_) => setState(() => outer++)),
      child: Column(
        mainAxisSize: .min,
        children: [
          Div(child: '内层 $inner 次   /   外层 $outer 次'),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: .center,
            children: [
              action('允许冒泡'),
              StopPropagation(child: action('只改内层')),
            ],
          ),
        ],
      ),
    ),
  );
}
// #endregion propagation

// #region relay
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
          style: const Style(bgColor: Color(0x16000000), alignment: Alignment.centerLeft),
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
      event: Event(onHorizontalDragUpdate: (e) => setState(() => outer = advance(e, outer))),
      child: Div(
        event: Event(
          cursor: SystemMouseCursors.resizeLeftRight,
          onHorizontalDragUpdate: (e) => setState(() => inner = advance(e, inner)),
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
// #endregion relay
