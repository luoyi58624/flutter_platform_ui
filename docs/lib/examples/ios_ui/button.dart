import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show LinearGradient;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Keep the cart while switching between iOS 18 and iOS 26.
@Preview(name: 'iOS 18 and 26 buttons', group: 'iOS', size: .new(640, 280))
Widget iosButtons() => const IosButtonsExample();

void main() => runApp(const IosButtonsExample());

/// Change the app preset while keeping the cart mounted.
class IosButtonsExample extends HookWidget {
  const IosButtonsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region version
    final version = useState<CupertinoVersion>(.ios18);
    final classic = version.value == .ios18;

    return IosStartExample(
      version: version.value,
      child: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: .min,
          spacing: 12,
          children: [
            Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Text(
                  classic ? 'iOS 18' : 'iOS 26',
                  style: const .new(fontWeight: .w600),
                ),
                CupertinoButton(
                  onTap: (_) => version.value = classic ? .ios26 : .ios18,
                  child: 'Switch',
                ),
              ],
            ),
            const _Cart(),
          ],
        ),
      ),
    );
    // #endregion version
  }
}

class _Cart extends HookWidget {
  const _Cart();

  // A colored backdrop makes the glass tint easier to see.
  static const _panel = Style(
    width: '100%',
    padding: .all(14),
    borderRadius: .all(.circular(22)),
    gradient: LinearGradient(
      angle: 120,
      colors: [.new(0xffe4e1ff), .new(0xffc7edff)],
    ),
    onDark: .new(
      gradient: LinearGradient(
        angle: 120,
        colors: [.new(0xff353360), .new(0xff143650)],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // #region usage
    final items = useState(0);

    return Div(
      style: _panel,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              Flexible(child: Text('Items: ${items.value}')),
              CupertinoButton(
                disabled: items.value == 0,
                onTap: (_) => items.value = 0,
                child: 'Reset',
              ),
            ],
          ),
          CupertinoButton.filled(
            block: true,
            onTap: (_) => items.value++,
            child: 'Add item',
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
