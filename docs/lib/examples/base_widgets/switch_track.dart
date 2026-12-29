import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Paint the track and label together.
class const BaseSwitchTrackExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final alerts = useState(true);

    Widget toggle(String name, {bool disabled = false}) => Switch(
      value: true,
      disabled: disabled,
      onChanged: name == 'Alerts' ? (v) => alerts.value = v : null,
      style: const .new(onDisabled: .new(opacity: .4)),
      labelBuilder: (indicator) => Row(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          SizedBox(width: 100, child: Div(child: name)),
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

    return Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        toggle('Alerts'),
        toggle('Sound', disabled: !alerts.value),
        toggle('Badges', disabled: !alerts.value),
      ],
    );
  }
}
