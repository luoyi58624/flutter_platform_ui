import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/win/app.dart' as win;

Widget winTestApp() => ComponentProvider(
  components: const Components(),
  child: Directionality(
    textDirection: .ltr,
    child: TapRegionSurface(child: Overlay.wrap(child: win.HomePage())),
  ),
);
