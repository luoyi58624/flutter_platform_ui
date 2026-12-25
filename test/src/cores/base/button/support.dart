import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';

final buttonSurface = find.byType(Button);

Widget buttons(Widget child) => Directionality(textDirection: .ltr, child: child);
