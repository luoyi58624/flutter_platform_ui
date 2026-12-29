import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollPhysics;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Stretch and bounce.
@Preview(name: 'Stretch and bounce', group: 'Scroll', size: .new(640, 284))
Widget scrollPhysics() => const ScrollPhysicsExample();

class const ScrollPhysicsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final selected = useState<(String, int)?>(null);

    // #region implementation
    Widget list(String title, ScrollPhysics physics) => Column(
      spacing: 10,
      children: [
        Div(
          style: const .new(fontWeight: .w600),
          child: title,
        ),
        Expanded(
          child: Scroll(
            physics: physics,
            // Allow mouse drags in desktop browsers.
            scrollBehavior: const ScrollBehavior().copyWith(
              dragDevices: {...const ScrollBehavior().dragDevices, .mouse},
            ),
            spacing: 4,
            children: <Widget>[
              for (var i = 1; i <= 32; i++)
                Div(
                  style: .new(
                    height: 42,
                    alignment: .center,
                    onTap: const .new(opacity: .75),
                    color: const .new(0xff205694),
                    bgColor: i.isOdd
                        ? const .new(0xffdceeff)
                        : const .new(0xffecf6ff),
                  ),
                  event: .new(
                    cursor: SystemMouseCursors.click,
                    onTap: (_) => selected.value = (title, i),
                  ),
                  child: selected.value == (title, i)
                      ? 'Picked Row $i'
                      : 'Row $i',
                ),
            ],
          ),
        ),
      ],
    );
    // #endregion implementation

    return SizedBox(
      height: 220,
      child: Row(
        spacing: 16,
        children: [
          // #region platforms
          Expanded(child: list('Clamp', .clamp)),
          Expanded(child: list('Bounce', .bounce)),
          // #endregion platforms
        ],
      ),
    );
  }
}
