import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 用每次移动的距离改变贴纸位置，边缘始终留在画板内。
class DragExample extends StatefulWidget {
  const DragExample({super.key});

  @override
  State<DragExample> createState() => _DragExampleState();
}

class _DragExampleState extends State<DragExample> {
  Offset position = Offset.zero;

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
            style: Style(
              bgColor: const Color(0xfffbefd7),
              borderRadius: BorderRadius.circular(16),
              alignment: Alignment.center,
            ),
            child: Div(
              style: Style(
                width: 88,
                height: 46,
                alignment: Alignment.center,
                transform: Transform.translate(
                  position.dx.clamp(-x, x),
                  position.dy.clamp(-y, y),
                ),
                borderRadius: BorderRadius.circular(10),
                bgColor: const Color(0xffb55d21),
                color: const Color(0xffffffff),
              ),
              event: Event(
                cursor: SystemMouseCursors.move,
                onDragUpdate: (e) => setState(() {
                  final next = position + e.delta;
                  position = Offset(next.dx.clamp(-x, x), next.dy.clamp(-y, y));
                }),
              ),
              child: '拖动我',
            ),
          );
        },
      ),
    ),
  );
}
