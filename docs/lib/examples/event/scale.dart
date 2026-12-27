import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 用每次手势开始时的大小和角度作基准。鼠标用户也可以点下方按钮试效果。
class ScaleExample extends StatefulWidget {
  const ScaleExample({super.key});

  @override
  State<ScaleExample> createState() => _ScaleExampleState();
}

class _ScaleExampleState extends State<ScaleExample> {
  double zoom = 1, angle = 0;
  double startZoom = 1, startAngle = 0;

  void start() {
    startZoom = zoom;
    startAngle = angle;
  }

  void update(double size, double rotation) => setState(() {
    zoom = size.clamp(.5, 1.8);
    angle = rotation;
  });

  Widget button(String title, VoidCallback action) => Div(
    event: Event(
      cursor: SystemMouseCursors.click,
      config: const EventConfig(keyboardActivation: .button),
      onTap: (_) => action(),
    ),
    style: Style(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      borderRadius: BorderRadius.circular(8),
      bgColor: const Color(0xffe9e6fa),
      color: const Color(0xff483b87),
    ),
    child: title,
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Div(
          event: Event(
            onScaleStart: (_) => start(),
            onScaleUpdate: (e) =>
                update(startZoom * e.scale, startAngle + e.rotation),
          ),
          style: Style(
            width: 276,
            height: 164,
            alignment: Alignment.center,
            bgColor: const Color(0xfff2f0fd),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Div(
            style: Style(transform: Transform.scale(zoom)),
            child: Div(
              style: Style(
                transform: Transform.rotate(angle),
                width: 74,
                height: 42,
                alignment: Alignment.center,
                bgColor: const Color(0xff6450b8),
                color: const Color(0xffffffff),
                borderRadius: BorderRadius.circular(10),
              ),
              child: '${(zoom * 100).round()}%',
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            button('放大', () => update(zoom + .2, angle)),
            button('旋转', () => update(zoom, angle + .3)),
            button('复原', () => update(1, 0)),
          ],
        ),
      ],
    ),
  );
}
