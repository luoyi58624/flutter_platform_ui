import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show PageDriver, PageView;

import 'action.dart';

class const ScrollPages({super.key}) extends StatefulWidget {
  @override
  State<ScrollPages> createState() => _PagesState();
}

class _PagesState extends State<ScrollPages> {
  final driver = PageDriver();
  static const duration = Duration(milliseconds: 300);

  @override
  void dispose() {
    driver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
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
    ],
  );
}
