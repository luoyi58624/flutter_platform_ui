import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('明暗模式互为反向', () {
    expect(Brightness.dark.isDark, isTrue);
    expect(Brightness.dark.reverse, Brightness.light);
    expect(Brightness.light.isDark, isFalse);
    expect(Brightness.light.reverse, Brightness.dark);
  });
}
