import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Skip a sold-out departure when the wheel settles.
@Preview(name: 'Departure wheel', group: 'iOS', size: .new(640, 324))
Widget iosPicker() =>
    const IosStartExample(version: .ios26, child: _Departure());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosPicker()));
}

class _Departure extends HookWidget {
  const _Departure();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final hour = useState(9);
    return SizedBox(
      width: 252,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Div(
            style: .new(color: Div.of(context).primary, fontWeight: .w600),
            child: 'Departure: ${hour.value}:00',
          ),
          CupertinoPicker<int>(
            modelValue: hour,
            semanticLabel: 'Departure time',
            items: [
              for (var time = 7; time <= 15; time++)
                .new(
                  value: time,
                  label: time == 10 ? '10:00 (full)' : '$time:00',
                  disabled: time == 10,
                ),
            ],
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
