import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Drag to preview and wait for confirmation.
class const BaseSwitchDragExample({super.key}) extends StatefulWidget {
  @override
  State<BaseSwitchDragExample> createState() => _BaseSwitchDragExampleState();
}

class _BaseSwitchDragExampleState extends State<BaseSwitchDragExample> {
  double? preview;

  @override
  Widget build(BuildContext context) => Switch(
    drag: (
      extent: (size) => size.width - 32,
      preview: (v) => setState(() => preview = v),
    ),
    onChanged: (_) => Future<void>.delayed(const .new(milliseconds: 650)),
    builder: (context, busy) {
      final on = Div.of(context).isSelected;
      final progress = preview ?? (on ? 1.0 : 0.0);
      return Div(
        style: .new(
          width: 112,
          height: 32,
          padding: const .all(3),
          alignment: AlignmentDirectional(progress * 2 - 1, 0),
          borderRadius: .circular(16),
          bgColor: .new(on ? 0xff087565 : 0xff697589),
        ),
        child: Div(
          style: .new(
            width: 26,
            height: 26,
            borderRadius: .circular(13),
            alignment: .center,
            bgColor: const .new(0xffffffff),
            color: const .new(0xff173d39),
          ),
          child: busy ? '...' : null,
        ),
      );
    },
    labelBuilder: (track) => Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        track,
        Div(
          child: preview == null
              ? 'Drag or tap'
              : '${(preview! * 100).round()}%',
        ),
      ],
    ),
  );
}
