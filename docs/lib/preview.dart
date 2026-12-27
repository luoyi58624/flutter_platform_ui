import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';

import 'main.dart' show MyApp;

/// Reuse the app's root widget. The preview host starts Flutter.
@Preview(name: 'Flutter example', size: Size(640, 360))
Widget appPreview() => const MyApp();
