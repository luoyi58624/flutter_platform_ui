import 'package:flutter_test/flutter_test.dart';

import 'side_button_cancel.dart' as side_button_cancel;
import 'tap_bounds_cancel.dart' as tap_bounds_cancel;
import 'tap_delay_boundary.dart' as tap_delay_boundary;
import 'tap_gesture_contract.dart' as tap_gesture_contract;
import 'touch_feedback.dart' as touch_feedback;
import 'touch_feedback_hold.dart' as touch_feedback_hold;

void main() {
  group('side_button_cancel', side_button_cancel.main);
  group('tap_bounds_cancel', tap_bounds_cancel.main);
  group('tap_delay_boundary', tap_delay_boundary.main);
  group('tap_gesture_contract', tap_gesture_contract.main);
  group('touch_feedback', touch_feedback.main);
  group('touch_feedback_hold', touch_feedback_hold.main);
}
