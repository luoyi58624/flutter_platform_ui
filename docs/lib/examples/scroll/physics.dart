import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollPhysics;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollPhysicsExample({super.key}) extends StatefulWidget {
  @override
  State<ScrollPhysicsExample> createState() => _PhysicsState();
}

class _PhysicsState extends State<ScrollPhysicsExample> {
  (String, int)? selected;

  @override
  Widget build(BuildContext context) => SizedBox(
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
          // Allow mouse drags in desktop browsers.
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
                  onTap: const .new(opacity: .75),
                  color: const .new(0xff205694),
                  bgColor: i.isOdd
                      ? const .new(0xffdceeff)
                      : const .new(0xffecf6ff),
                ),
                event: .new(
                  cursor: SystemMouseCursors.click,
                  onTap: (_) => setState(() => selected = (title, i)),
                ),
                child: selected == (title, i) ? 'Picked Row $i' : 'Row $i',
              ),
          ],
        ),
        // #endregion scroll
      ),
    ],
  );
}
