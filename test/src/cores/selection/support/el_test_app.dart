import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../div/support/el_test_app.dart' as host;
import 'components.dart';

export '../../div/support/el_test_app.dart' show ElTestScaffold;

class ElTestApp extends host.ElTestApp {
  const ElTestApp({super.key, super.home, super.builder, super.navigatorKey, super.scrollBehavior});

  @override
  Widget build(BuildContext context) =>
      ComponentProvider(components: const TestSelectionComponents(), child: super.build(context));
}
