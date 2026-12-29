import 'package:core_widgets/base_widgets.dart'
    show Button, Dropdown, PopupBubble;
import 'package:core_widgets/cores.dart' show Div, Popup;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Dropdown panel with a speech bubble.
class const BaseDropdownExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final color = useState('Teal');

    return Dropdown(
      transition: const .expand(),
      spacing: 10,
      popupBuilder: (_, child) => PopupBubble(
        color: const .new(0xff20334b),
        radius: .circular(10),
        child: child,
      ),
      builder: (panel) => Padding(
        padding: const .all(12),
        child: Wrap(
          spacing: 10,
          children: [
            for (final (name, shade) in [
              ('Teal', 0xff087565),
              ('Blue', 0xff285ac9),
              ('Plum', 0xff8848a5),
            ])
              Button(
                semanticLabel: name,
                style: .new(
                  width: 34,
                  height: 34,
                  bgColor: .new(shade),
                  borderRadius: .circular(17),
                  color: const .new(0xffffffff),
                ),
                onTap: (_) {
                  color.value = name;
                  Popup.of(panel).close();
                },
                child: name == color.value ? '*' : null,
              ),
          ],
        ),
      ),
      child: Div(
        style: .new(
          padding: const .all(12),
          borderRadius: .circular(9),
          bgColor: const .new(0xffe8eff8),
          color: const .new(0xff18385c),
        ),
        child: 'Color: ${color.value}',
      ),
    );
  }
}
