import 'package:platform_ui/platform_ui.dart';
import 'package:example/src/examples/win/app.dart' as win;

Widget winTestApp() => ElComponentProvider(
  components: Win10Components(),
  child: Directionality(
    textDirection: .ltr,
    child: TapRegionSurface(child: Overlay.wrap(child: win.HomePage())),
  ),
);
