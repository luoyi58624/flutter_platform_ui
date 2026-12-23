import 'package:base_ui/base_ui.dart' show ElSelectionConfiguration;
import 'package:flutter/widgets.dart';

import '../../div/support/el_test_app.dart' as host;
import 'behavior.dart';

export '../../div/support/el_test_app.dart' show ElTestScaffold;

class ElTestApp extends host.ElTestApp {
  const ElTestApp({super.key, super.home, super.builder, super.navigatorKey, super.scrollBehavior});

  @override
  Widget build(BuildContext context) =>
      ElSelectionConfiguration(behavior: const TestSelectionBehavior(), child: super.build(context));
}
