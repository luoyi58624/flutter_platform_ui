import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/win/app.dart' as win;

Widget winTestApp() {
  Components.instance = const Components();
  return App(
    child: Directionality(
      textDirection: .ltr,
      child: TapRegionSurface(child: Overlay.wrap(child: win.HomePage())),
    ),
  );
}
