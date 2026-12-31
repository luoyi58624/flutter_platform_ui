import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Ripple feedback at two button heights.
@Preview(name: 'Tap the buttons', group: 'Material 2', size: .new(640, 200))
Widget m2Ripple() => const AndroidStartExample(child: AndroidRippleExample());

/// Compare ripple clipping on short and tall buttons.
class const AndroidRippleExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final normal = useState(0);
    final tall = useState(0);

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
    );
    final right = Button(
      variant: .text,
      style: face.copyWith(height: 72),
      onTap: (_) => tall.value++,
      child: 'Tall',
    );
    // #endregion usage

    // #region implementation
    Widget sample(Widget button, int taps) => Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [button, Text('Taps: $taps')],
    );

    return Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [sample(left, normal.value), sample(right, tall.value)],
    );
    // #endregion implementation
  }
}
