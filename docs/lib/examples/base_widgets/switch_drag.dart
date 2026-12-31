import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useState, useValueNotifier;

import '../cores/start.dart' show CoreExample;

/// Drag to preview and wait for confirmation.
@Preview(
  name: 'Drag to preview and wait for confirmation',
  group: 'Base widgets',
  size: .new(640, 184),
)
Widget baseSwitchDrag() => const CoreExample(child: BaseSwitchDragExample());

/// Drag to preview and wait for confirmation.
class const BaseSwitchDragExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final enabled = useValueNotifier(false);
    return DragSwitch(
      model: enabled,
      onConfirm: (next) async {
        await Future<void>.delayed(const .new(milliseconds: 650));
      },
    );
    // #endregion usage
  }
}

// #region implementation
/// Preview the drag locally and commit only after confirmation.
class const DragSwitch({
  super.key,
  required final ValueNotifier<bool> model,
  required final Future<void> Function(bool next) onConfirm,
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final preview = useState<double?>(null);

    return Switch(
      drag: (
        extent: (size) => size.width - 32,
        preview: (v) => preview.value = v,
      ),
      modelValue: model,
      onChanged: onConfirm,
      builder: (context, busy) {
        final on = Div.of(context).isSelected;
        final progress = preview.value ?? (on ? 1.0 : 0.0);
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
            child: preview.value == null
                ? 'Drag or tap'
                : '${(preview.value! * 100).round()}%',
          ),
        ],
      ),
    );
  }
}
// #endregion implementation
