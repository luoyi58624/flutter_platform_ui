import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/flutter_widgets.dart';

import 'gallery.dart';

void main() {
  Components.instance = const .new();
  runApp(const App(child: ExampleGallery()));
}
