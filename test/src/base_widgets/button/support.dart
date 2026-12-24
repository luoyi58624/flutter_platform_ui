import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final buttonSurface = find.byType(Button);

Widget buttons(Widget child) => Directionality(textDirection: .ltr, child: child);
