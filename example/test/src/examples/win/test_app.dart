import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/win/app.dart' as win;
import 'package:material2_ui/material2_ui.dart';

Widget winTestApp() => Material2Root(
  child: Directionality(
    textDirection: .ltr,
    child: TapRegionSurface(child: Overlay.wrap(child: win.HomePage())),
  ),
);
