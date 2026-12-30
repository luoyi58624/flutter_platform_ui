import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Button hit area and ripple bounds.
@Preview(name: 'Tap the grey edges', group: 'Material 2', size: .new(640, 200))
Widget m2Ripple() => const AndroidStartExample(child: AndroidRippleExample());

/// Compare the hit area and the painted surface at the same pointer offset.
class const AndroidRippleExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final normal = useState(0);
    final extended = useState(0);

    const face = Style(
      width: 104,
      height: 36,
      padding: .zero,
      borderRadius: .all(.circular(4)),
      bgColor: .new(0xffe9ddff),
      color: .new(0xff492581),
      fontWeight: .w500,
    );
    final left = Button(
      style: face,
      onTap: (_) => normal.value++,
      child: 'Normal',
    ).withRipple();
    final right = AndroidButton(
      variant: .text,
      style: face,
      // Exaggerate the extra space so the edges are easy to try.
      minTapHeight: 92,
      onTap: (_) => extended.value++,
      child: 'Extended',
    );
    // #endregion usage

    // #region implementation
    // The guides only mark the edges. Neither one handles taps.
    const guide = Div(
      style: .new(
        width: 104,
        height: 28,
        fontSize: 12,
        alignment: .center,
        bgColor: .new(0xffe5e8ed),
        color: .new(0xff364457),
      ),
      child: 'Tap here',
    );
    Widget sample(Widget button, int taps) => Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        Stack(
          alignment: .center,
          children: [
            const Column(
              mainAxisSize: .min,
              children: [guide, SizedBox(height: 36), guide],
            ),
            button,
          ],
        ),
        Text('Taps: $taps'),
      ],
    );

    return Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [sample(left, normal.value), sample(right, extended.value)],
    );
    // #endregion implementation
  }
}
