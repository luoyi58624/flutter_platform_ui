import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('选项按标签、值和禁用状态比较', () {
    final option = ElOption(label: '选项', value: 1, disabled: false);
    expect(option, const ElOption(label: '选项', value: 1, disabled: false));
    expect(option, isNot(const ElOption(label: '其他', value: 1, disabled: false)));
    expect(option, isNot(const ElOption(label: '选项', value: 2, disabled: false)));
    expect(option, isNot(const ElOption(label: '选项', value: 1, disabled: true)));
  });
}
