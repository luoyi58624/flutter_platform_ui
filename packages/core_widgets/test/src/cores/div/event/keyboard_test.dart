import 'package:flutter_test/flutter_test.dart';

import 'focus.dart' as focus;
import 'key_repeat.dart' as key_repeat;
import 'keyboard_tap.dart' as keyboard_tap;

void main() {
  group('focus', focus.main);
  group('key_repeat', key_repeat.main);
  group('keyboard_tap', keyboard_tap.main);
}
