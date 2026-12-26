import 'package:core_widgets/base_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('选项按标签、值和禁用状态比较', () {
    final option = Option(label: '选项', value: 1, disabled: false);
    expect(option, const Option(label: '选项', value: 1, disabled: false));
    expect(option, isNot(const Option(label: '其他', value: 1, disabled: false)));
    expect(option, isNot(const Option(label: '选项', value: 2, disabled: false)));
    expect(option, isNot(const Option(label: '选项', value: 1, disabled: true)));
  });
}
