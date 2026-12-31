import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show DesktopScrollbar, Div, NoScrollbar, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import 'start.dart' show CoreExample;

/// Scrollbar modes.
@Preview(name: 'Scrollbar modes', group: 'Scroll', size: .new(640, 314))
Widget scrollBars() => const CoreExample(child: ScrollBarsExample());

/// Keep the scroll position when replacing the scrollbar.
class const ScrollBarsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final mode = useState('Always');

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        ScrollbarPicker(
          value: mode.value,
          onChanged: (next) => mode.value = next,
        ),
        SizedBox(
          height: 172,
          child: Scroll(
            scrollbar: mode.value == 'Hide'
                ? const NoScrollbar()
                : DesktopScrollbar(
                    alwaysVisible: true,
                    interactive: mode.value == 'Always',
                    thickness: 8,
                    activeThickness: 12,
                    thumbColor: const .new(0xff087565),
                    dragColor: const .new(0xff5541ac),
                    trackColor: const .new(0x19087565),
                  ),
            children: <Widget>[for (var i = 0; i < 24; i++) HourRow(hour: i)],
          ),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Switch the scrollbar mode without replacing the scroll view.
class const ScrollbarPicker({
  super.key,
  required final String value,
  required final ValueChanged<String> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: [
      for (final label in ['Always', 'Static', 'Hide'])
        Button(
          style: .new(
            padding: const .symmetric(horizontal: 12, vertical: 8),
            borderRadius: .circular(8),
            bgColor: .new(label == value ? 0xff087565 : 0xffeaf1ef),
            color: .new(label == value ? 0xffffffff : 0xff28534c),
          ),
          onTap: (_) => onChanged(label),
          child: label,
        ),
    ],
  );
}

/// Render one hour with alternating row colors.
class const HourRow({super.key, required final int hour})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      height: 36,
      padding: const .symmetric(horizontal: 12),
      alignment: .centerLeft,
      bgColor: .new(hour.isEven ? 0xffeef6f4 : 0xfff7fbfa),
      color: const .new(0xff214f48),
    ),
    child:
        '${hour.toString().padLeft(2, '0')}:00    ${hour < 8 ? 'Night' : 'Day'}',
  );
}
// #endregion implementation
