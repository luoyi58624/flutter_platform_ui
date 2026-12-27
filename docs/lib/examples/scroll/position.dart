import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollDriver;
import 'package:core_widgets/flutter_widgets.dart';

import 'action.dart';

class const ScrollPositionExample({super.key}) extends StatefulWidget {
  @override
  State<ScrollPositionExample> createState() => _PositionState();
}

class _PositionState extends State<ScrollPositionExample> {
  final driver = ScrollDriver();

  @override
  void dispose() {
    driver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      Wrap(
        spacing: 8,
        children: [
          Jump(label: '回到开头', run: () => driver.jumpTo(0)),
          Jump(
            label: '滚到末尾',
            run: () => driver.animateTo(
              driver.position.maxScrollExtent,
              duration: const .new(milliseconds: 400),
            ),
          ),
        ],
      ),
      SizedBox(
        height: 160,
        child: Scroll.single(
          controller: driver,
          primary: true,
          child: Div(
            style: const .new(
              padding: .all(16),
              color: .new(0xff205694),
              bgColor: .new(0xffecf6ff),
            ),
            child: [for (var i = 1; i <= 24; i++) '第 $i 段'].join('\n\n'),
          ),
        ),
      ),
    ],
  );
}
