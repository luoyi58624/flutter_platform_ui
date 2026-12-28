import 'package:flutter_test/flutter_test.dart';

import 'scale_gesture_contract.dart' as scale_gesture_contract;
import 'scale_scroll.dart' as scale_scroll;
import 'scale_two_finger.dart' as scale_two_finger;

void main() {
  group('scale_gesture_contract', scale_gesture_contract.main);
  group('scale_scroll', scale_scroll.main);
  group('scale_two_finger', scale_two_finger.main);
}
