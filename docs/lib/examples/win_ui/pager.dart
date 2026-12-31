import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Flip view, page numbers and dots.
@Preview(
  name: 'Flip view, page numbers and dots',
  group: 'Windows',
  size: .new(640, 348),
)
Widget winPager() => const WinStartExample(child: WinPagerExample());

/// Flip view, page numbers and dots.
class const WinPagerExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final page = useState(0);

    void select(int next) => page.value = next;

    return SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          SizedBox(
            height: 152,
            child: WinFlipView(
              itemCount: 9,
              selectedIndex: page.value,
              onChanged: select,
              itemBuilder: (_, i) => PageSlide(index: i),
            ),
          ),
          WinPipsPager(
            pageCount: 9,
            selectedIndex: page.value,
            onChanged: select,
            showButtons: false,
          ),
          WinPagerControl(
            pageCount: 9,
            selectedIndex: page.value,
            onChanged: select,
            maxVisible: 5,
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Draw one slide using the page index.
class const PageSlide({super.key, required final int index})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      alignment: .center,
      fontSize: 24,
      bgColor: .new([0xffdce9fd, 0xffd3ede6, 0xfffae9d9][index % 3]),
      color: const .new(0xff213961),
    ),
    child: 'Slide ${index + 1}',
  );
}
// #endregion implementation
