import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useRef, useState;

/// Pinch and rotate.
@Preview(name: 'Pinch and rotate', group: 'EventEngin', size: .new(640, 296))
Widget eventScale() => const ScaleExample();

/// Use the scale and angle at gesture start as the baseline.
class ScaleExample extends HookWidget {
  const ScaleExample({super.key});

  @override
  Widget build(BuildContext context) {
    final zoom = useState<double>(1);
    final angle = useState<double>(0);
    final startZoom = useRef<double>(1);
    final startAngle = useRef<double>(0);

    void start() {
      startZoom.value = zoom.value;
      startAngle.value = angle.value;
    }

    void update(double size, double rotation) {
      zoom.value = size.clamp(.5, 1.8);
      angle.value = rotation;
    }

    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            event: .new(
              onScaleStart: (_) => start(),
              onScaleUpdate: (e) => update(
                startZoom.value * e.scale,
                startAngle.value + e.rotation,
              ),
            ),
            style: .new(
              width: 276,
              height: 164,
              alignment: .center,
              bgColor: const .new(0xfff2f0fd),
              borderRadius: .circular(16),
            ),
            child: Div(
              style: .new(transform: .scale(zoom.value)),
              child: Div(
                style: .new(
                  transform: .rotate(angle.value),
                  width: 74,
                  height: 42,
                  alignment: .center,
                  bgColor: const .new(0xff6450b8),
                  color: const .new(0xffffffff),
                  borderRadius: .circular(10),
                ),
                child: '${(zoom.value * 100).round()}%',
              ),
            ),
          ),
          // #region controls
          Wrap(
            spacing: 8,
            children: [
              ScaleAction(
                label: 'Zoom',
                onPressed: () => update(zoom.value + .2, angle.value),
              ),
              ScaleAction(
                label: 'Turn',
                onPressed: () => update(zoom.value, angle.value + .3),
              ),
              ScaleAction(label: 'Reset', onPressed: () => update(1, 0)),
            ],
          ),
          // #endregion controls
        ],
      ),
    );
  }
}

// #region implementation
/// Expose the same transform to pointer and keyboard input.
class const ScaleAction({
  super.key,
  required final String label,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    event: .new(
      config: const .new(keyboardActivation: .button),
      onTap: (_) => onPressed(),
    ),
    style: .new(
      padding: const .symmetric(horizontal: 12, vertical: 8),
      borderRadius: .circular(8),
      bgColor: const .new(0xffe9e6fa),
      color: const .new(0xff483b87),
      cursor: SystemMouseCursors.click,
    ),
    child: label,
  );
}
// #endregion implementation
