import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useState, useValueNotifier;

import '../cores/start.dart' show CoreExample;

/// Paint the track and label together.
@Preview(
  name: 'Paint the track and label together',
  group: 'Base widgets',
  size: .new(640, 210),
)
Widget baseSwitchTrack() => const CoreExample(child: BaseSwitchTrackExample());

/// Paint the track and label together.
class const BaseSwitchTrackExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final alerts = useState(true);
    final sound = useValueNotifier(true);
    final badges = useValueNotifier(true);

    return Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        SwitchRow(label: 'Alerts', model: alerts),
        SwitchRow(label: 'Sound', model: sound, disabled: !alerts.value),
        SwitchRow(label: 'Badges', model: badges, disabled: !alerts.value),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// A single hit target for the label and its animated track.
class const SwitchRow({
  super.key,
  required final String label,
  required final ValueNotifier<bool> model,
  final bool disabled = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Switch(
    modelValue: model,
    disabled: disabled,
    style: const .new(onDisabled: .new(opacity: .4)),
    labelBuilder: (indicator) => Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        SizedBox(width: 100, child: Div(child: label)),
        indicator,
      ],
    ),
    builder: (context, _) {
      final on = Div.of(context).isSelected;
      return Div(
        style: .new(
          width: 48,
          height: 28,
          padding: const .all(3),
          borderRadius: .circular(14),
          alignment: on ? .centerRight : .centerLeft,
          bgColor: .new(on ? 0xff087565 : 0xff8793a6),
          transition: const [.all(.new(milliseconds: 180))],
        ),
        child: Div(
          style: .new(
            width: 22,
            height: 22,
            bgColor: const .new(0xffffffff),
            borderRadius: .circular(11),
          ),
        ),
      );
    },
  );
}
// #endregion implementation
