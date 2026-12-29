import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Flip view, page numbers and dots.
class const WinPagerExample({super.key}) extends StatefulWidget {
  @override
  State<WinPagerExample> createState() => _WinPagerExampleState();
}

class _WinPagerExampleState extends State<WinPagerExample> {
  int page = 0;
  void select(int next) => setState(() => page = next);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 320,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        SizedBox(
          height: 152,
          child: WinFlipView(
            itemCount: 9,
            selectedIndex: page,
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
          selectedIndex: page,
          onChanged: select,
          showButtons: false,
        ),
        WinPagerControl(
          pageCount: 9,
          selectedIndex: page,
          onChanged: select,
          maxVisible: 5,
        ),
      ],
    ),
  );
}
