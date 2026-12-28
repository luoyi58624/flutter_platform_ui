import 'package:flutter_test/flutter_test.dart';

import 'activate_reparent.dart' as activate_reparent;
import 'focus.dart' as focus;
import 'focus_bridge.dart' as focus_bridge;
import 'focus_visible.dart' as focus_visible;
import 'inheritance.dart' as inheritance;
import 'inputs.dart' as inputs;
import 'public_api.dart' as public_api;
import 'reparent.dart' as reparent;
import 'value_listenable_child.dart' as value_listenable_child;

void main() {
  group('activate_reparent', activate_reparent.main);
  group('focus', focus.main);
  group('focus_bridge', focus_bridge.main);
  group('focus_visible', focus_visible.main);
  group('inheritance', inheritance.main);
  group('inputs', inputs.main);
  group('public_api', public_api.main);
  group('reparent', reparent.main);
  group('value_listenable_child', value_listenable_child.main);
}
