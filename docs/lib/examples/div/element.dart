import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';

/// Read each animation frame in the label, not the parent.
class ElementExample extends StatefulWidget {
  const ElementExample({super.key});

  @override
  State<ElementExample> createState() => _ElementExampleState();
}

class _ElementExampleState extends State<ElementExample> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      selected: expanded,
      style: .new(
        width: 144,
        height: 48,
        alignment: .center,
        borderRadius: .circular(12),
        bgColor: const .new(0xff2454a6),
        onSelected: const .new(width: 216, bgColor: .new(0xff087568)),
        transition: const [
          .field(.width, .new(milliseconds: 600), Curves.linear),
        ],
      ),
      event: .new(onTap: (_) => setState(() => expanded = !expanded)),
      // #region read
      child: Builder(
        builder: (context) {
          // This context is below the target Div.
          final node = Div.of(context).element;
          return ListenableBuilder(
            listenable: node.styleChanges,
            builder: (context, _) {
              // For percentages or auto, read boxSize after layout.
              final current = node.currentStyle.box.width!.pxPart.round();
              final target = node.targetStyle.box.width!.pxPart.round();
              return Text(
                '$current → $target',
                style: const .new(fontSize: 14, color: .new(0xffffffff)),
              );
            },
          );
        },
      ),
      // #endregion read
    ),
  );
}
