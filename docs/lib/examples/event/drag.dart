import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Drag a sticker.
@Preview(name: 'Drag a sticker', group: 'EventEngin', size: .new(640, 196))
Widget eventDrag() => const DragExample();

/// Keep the sticker inside the canvas.
class DragExample extends HookWidget {
  const DragExample({super.key});

  @override
  Widget build(BuildContext context) {
    final position = useState<Offset>(.zero);

    return Center(
      child: SizedBox(
        width: 276,
        height: 148,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final x = (bounds.maxWidth - 88).clamp(0.0, double.infinity) / 2;
            final y = (bounds.maxHeight - 46).clamp(0.0, double.infinity) / 2;
            return Div(
              style: .new(
                bgColor: const .new(0xfffbefd7),
                borderRadius: .circular(16),
                alignment: .center,
              ),
              child: Div(
                style: .new(
                  width: 88,
                  height: 46,
                  alignment: .center,
                  transform: .translate(
                    position.value.dx.clamp(-x, x),
                    position.value.dy.clamp(-y, y),
                  ),
                  borderRadius: .circular(10),
                  bgColor: const .new(0xffb55d21),
                  color: const .new(0xffffffff),
                  cursor: SystemMouseCursors.move,
                ),
                event: .new(
                  onDragUpdate: (e) {
                    final next = position.value + e.delta;
                    position.value = .new(
                      next.dx.clamp(-x, x),
                      next.dy.clamp(-y, y),
                    );
                  },
                ),
                child: 'Drag me',
              ),
            );
          },
        ),
      ),
    );
  }
}
