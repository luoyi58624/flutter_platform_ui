import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Flip view, page numbers and dots.
class const WinPagerExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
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
              itemBuilder: (_, i) => Div(
                style: .new(
                  alignment: .center,
                  fontSize: 24,
                  bgColor: .new([0xffdce9fd, 0xffd3ede6, 0xfffae9d9][i % 3]),
                  color: const .new(0xff213961),
                ),
                child: 'Slide ${i + 1}',
              ),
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
  }
}
