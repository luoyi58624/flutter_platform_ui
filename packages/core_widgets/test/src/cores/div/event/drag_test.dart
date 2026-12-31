import 'package:flutter_test/flutter_test.dart';

import 'ancestor_drag_consumer.dart' as ancestor_drag_consumer;
import 'drag_gesture_contract.dart' as drag_gesture_contract;
import 'drag_interaction.dart' as drag_interaction;
import 'drag_pointer_lock.dart' as drag_pointer_lock;
import 'drag_relay.dart' as drag_relay;
import 'drag_replacement_tap.dart' as drag_replacement_tap;
import 'drag_velocity.dart' as drag_velocity;

void main() {
  group('ancestor_drag_consumer', ancestor_drag_consumer.main);
  group('drag_gesture_contract', drag_gesture_contract.main);
  group('drag_interaction', drag_interaction.main);
  group('drag_pointer_lock', drag_pointer_lock.main);
  group('drag_relay', drag_relay.main);
  group('drag_replacement_tap', drag_replacement_tap.main);
  group('drag_velocity', drag_velocity.main);
}
