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

void main() {
  Components.instance = const CupertinoComponents();
  runApp(const App(child: IosButtonsExample()));
}

/// Change the app preset while keeping the cart mounted.
class IosButtonsExample extends HookWidget {
  const IosButtonsExample({super.key});

  // The color change crosses the controls so the same backdrop shows through
  // both neutral and tinted glass, even before the cart has any items.
  static const _panel = Style(
    width: 300,
    padding: .all(16),
    borderRadius: .all(.circular(34)),
    gradient: LinearGradient(
      angle: 135,
      stops: [0, .54, .55, .72, .73, 1],
      colors: [
        .new(0xfffff4db),
        .new(0xffffbfa5),
        .new(0xffd7f5ff),
        .new(0xff89caff),
        .new(0xffa6baff),
        .new(0xff7986ef),
      ],
    ),
    onDark: .new(
      gradient: LinearGradient(
        angle: 135,
        stops: [0, .54, .55, .72, .73, 1],
        colors: [
          .new(0xff151634),
          .new(0xff5145ac),
          .new(0xff067b99),
          .new(0xff154485),
          .new(0xff283267),
          .new(0xff0d1736),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // #region version
    final version = useState<CupertinoVersion>(.ios18);
    final classic = version.value == .ios18;

    return IosStartExample(
      version: version.value,
      child: Div(
        style: _panel,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            Wrap(
              alignment: .spaceBetween,
              crossAxisAlignment: .center,
              runSpacing: 6,
              children: [
                Text(
                  classic ? 'iOS 18' : 'iOS 26',
                  style: const .new(fontWeight: .w600),
                ),
                Button(
                  onTap: (_) {
                    version.value = classic ? .ios26 : .ios18;
                    Components.instance = CupertinoComponents(
                      version: version.value,
                    );
                  },
                  child: 'Switch',
                ),
              ],
            ),
            _Cart(),
          ],
        ),
      ),
    );
    // #endregion version
  }
}

class _Cart extends HookWidget {
  const _Cart();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final items = useState(0);

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        Wrap(
          alignment: .spaceBetween,
          crossAxisAlignment: .center,
          runSpacing: 6,
          children: [
            Text('Items: ${items.value}'),
            Button(
              disabled: items.value == 0,
              onTap: (_) => items.value = 0,
              child: 'Reset',
            ),
          ],
        ),
        Button(
          variant: .flat,
          block: true,
          onTap: (_) => items.value++,
          child: 'Add item',
        ),
      ],
    );
    // #endregion usage
  }
}
