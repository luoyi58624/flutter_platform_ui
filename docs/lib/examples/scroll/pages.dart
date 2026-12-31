import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;
import 'package:core_widgets/widgets.dart' show PageDriver, PageView;
import 'package:flutter/widget_previews.dart' show Preview;

import 'action.dart';

/// Paging.
@Preview(name: 'Paging', group: 'Scroll', size: .new(640, 282))
Widget scrollPages() => const ScrollPages();

class const ScrollPages({super.key}) extends HookWidget {
  static const duration = Duration(milliseconds: 300);

  @override
  Widget build(BuildContext context) {
    final driver = useMemoized(PageDriver.new);
    useEffect(() => driver.dispose, [driver]);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region usage
        SizedBox(
          height: 152,
          child: PageView(
            controller: driver,
            children: [
              for (var i = 1; i <= 5; i++)
                Div(
                  style: .new(
                    alignment: .center,
                    color: const .new(0xff105d50),
                    bgColor: i.isEven
                        ? const .new(0xffdceeff)
                        : const .new(0xffd8f5ed),
                  ),
                  child: 'Page $i',
                ),
            ],
          ),
        ),
        // #endregion usage
        // #region actions
        Wrap(
          spacing: 8,
          children: [
            Jump(
              label: 'Prev',
              run: () => driver.previousPage(duration: duration),
            ),
            Jump(
              label: 'Next',
              run: () => driver.nextPage(duration: duration),
            ),
          ],
        ),
        // #endregion actions
      ],
    );
  }
}
