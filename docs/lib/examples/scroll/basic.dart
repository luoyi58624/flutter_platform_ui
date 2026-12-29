import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

/// Vertical and horizontal.
@Preview(name: 'Vertical and horizontal', group: 'Scroll', size: .new(640, 288))
Widget scrollBasic() => const ScrollBasic();

class const ScrollBasic({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      // #region vertical
      SizedBox(
        height: 132,
        child: Scroll(
          spacing: 6,
          children: <Widget>[
            for (var i = 1; i <= 12; i++)
              Div(
                style: .new(
                  height: 40,
                  alignment: .center,
                  color: const .new(0xff205694),
                  bgColor: i.isOdd
                      ? const .new(0xffdceeff)
                      : const .new(0xffecf6ff),
                ),
                child: 'Row $i',
              ),
          ],
        ),
      ),
      // #endregion vertical
      // #region horizontal
      SizedBox(
        height: 64,
        child: Scroll(
          scrollAxis: .horizontal,
          spacing: 8,
          children: <Widget>[
            for (var i = 1; i <= 12; i++)
              Div(
                style: .new(
                  width: 88,
                  alignment: .center,
                  borderRadius: .circular(10),
                  color: const .new(0xff086457),
                  bgColor: const .new(0xffd8f5ed),
                ),
                child: 'Col $i',
              ),
          ],
        ),
      ),
      // #endregion horizontal
    ],
  );
}
