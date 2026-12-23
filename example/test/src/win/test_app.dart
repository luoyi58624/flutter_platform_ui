import 'package:base_ui/base_ui.dart';
import 'package:example/main.dart' show MyComponents;
import 'package:example/src/examples/win/app.dart' as win;

Widget winTestApp() => ElComponentProvider(
  components: const MyComponents(),
  child: Directionality(
    textDirection: .ltr,
    child: TapRegionSurface(child: Overlay.wrap(child: win.HomePage())),
  ),
);
