import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Use the scale and angle at gesture start as the baseline.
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
    event: .new(
      cursor: SystemMouseCursors.click,
      config: const .new(keyboardActivation: .button),
      onTap: (_) => action(),
    ),
    style: .new(
      padding: const .symmetric(horizontal: 12, vertical: 8),
      borderRadius: .circular(8),
      bgColor: const .new(0xffe9e6fa),
      color: const .new(0xff483b87),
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
          event: .new(
            onScaleStart: (_) => start(),
            onScaleUpdate: (e) =>
                update(startZoom * e.scale, startAngle + e.rotation),
          ),
          style: .new(
            width: 276,
            height: 164,
            alignment: .center,
            bgColor: const .new(0xfff2f0fd),
            borderRadius: .circular(16),
          ),
          child: Div(
            style: .new(transform: .scale(zoom)),
            child: Div(
              style: .new(
                transform: .rotate(angle),
                width: 74,
                height: 42,
                alignment: .center,
                bgColor: const .new(0xff6450b8),
                color: const .new(0xffffffff),
                borderRadius: .circular(10),
              ),
              child: '${(zoom * 100).round()}%',
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            button('Zoom', () => update(zoom + .2, angle)),
            button('Turn', () => update(zoom, angle + .3)),
            button('Reset', () => update(1, 0)),
          ],
        ),
      ],
    ),
  );
}
