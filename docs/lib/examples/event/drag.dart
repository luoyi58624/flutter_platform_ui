import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Keep the sticker inside the canvas.
class DragExample extends StatefulWidget {
  const DragExample({super.key});

  @override
  State<DragExample> createState() => _DragExampleState();
}

class _DragExampleState extends State<DragExample> {
  Offset position = .zero;

  @override
  Widget build(BuildContext context) => Center(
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
                  position.dx.clamp(-x, x),
                  position.dy.clamp(-y, y),
                ),
                borderRadius: .circular(10),
                bgColor: const .new(0xffb55d21),
                color: const .new(0xffffffff),
              ),
              event: .new(
                cursor: SystemMouseCursors.move,
                onDragUpdate: (e) => setState(() {
                  final next = position + e.delta;
                  position = .new(next.dx.clamp(-x, x), next.dy.clamp(-y, y));
                }),
              ),
              child: 'Drag me',
            ),
          );
        },
      ),
    ),
  );
}
