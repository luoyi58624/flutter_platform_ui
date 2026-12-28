import 'package:core_widgets/cores.dart'
    show AndroidScrollPhysics, Div, IosScrollPhysics, Scroll, ScrollPhysics;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollPhysicsExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 220,
    child: Row(
      spacing: 16,
      children: [
        // #region platforms
        Expanded(child: list('Android', const AndroidScrollPhysics())),
        Expanded(child: list('iOS', const IosScrollPhysics())),
        // #endregion platforms
      ],
    ),
  );

  Widget list(String title, ScrollPhysics physics) => Column(
    spacing: 10,
    children: [
      Div(
        style: const .new(fontWeight: .w600),
        child: title,
      ),
      Expanded(
        // #region scroll
        child: Scroll(
          physics: physics,
          // 让桌面浏览器也能用鼠标按住内容拖动。
          scrollBehavior: const ScrollBehavior().copyWith(
            dragDevices: {...const ScrollBehavior().dragDevices, .mouse},
          ),
          spacing: 4,
          children: [
            for (var i = 1; i <= 32; i++)
              Div(
                style: .new(
                  height: 42,
                  alignment: .center,
                  color: const .new(0xff205694),
                  bgColor: i.isOdd
                      ? const .new(0xffdceeff)
                      : const .new(0xffecf6ff),
                ),
                child: '第 $i 行',
              ),
          ],
        ),
        // #endregion scroll
      ),
    ],
  );
}
