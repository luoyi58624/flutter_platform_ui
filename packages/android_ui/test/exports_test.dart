import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  test('M2 入口直接提供模型和分组，不要求应用导入基础控件', () {
    const tab = TabItem(value: 1, label: '首页');
    const item = ButtonGroupItem(value: 1, child: '首页');
    const option = SelectOption(value: 1, label: '首页');
    expect(const AndroidTabs<int>(tabs: [tab]).tabs.single.value, 1);
    expect(const AndroidButtonGroup<int>(items: [item]).items.single.value, 1);
    expect(const AndroidSelect<int>(options: [option]).options.single.value, 1);
    expect([AndroidRadioGroup, AndroidCheckboxGroup, AndroidTagGroup, AndroidListGroup], hasLength(4));
  });

  test('所有基础组件转导都显式限定名称，不暴露 M2 已包装的实现', () {
    final entry = File('lib/android_ui.dart').readAsStringSync();
    final exports = RegExp(r"export 'package:core_widgets/([^']+)'([^;]*);").allMatches(entry);
    expect(exports, isNotEmpty);
    for (final match in exports) {
      expect(match[1], isNot(startsWith('src/')));
      final clause = match[2]!.trim();
      expect(clause, matches(RegExp(r'^show\s+')));
      final names = clause.substring(4).split(',').map((name) => name.trim());
      const implementations = {
        'AppBar',
        'ContextMenu',
        'Scaffold',
        'Badge',
        'Divider',
        'Skeleton',
        'Preview',
        'LoadingWidget',
        'Watermark',
        'RadioGroup',
        'CheckboxGroup',
        'ListGroup',
        'TagGroup',
        'Form',
        'FormItem',
        'BottomTabBar',
        'Button',
        'ButtonGroup',
        'Card',
        'Checkbox',
        'DatePicker',
        'Dialog',
        'DialogActions',
        'Drawer',
        'Dropdown',
        'GroupBox',
        'Input',
        'InputNumber',
        'ListTile',
        'MenuBar',
        'Notice',
        'Picker',
        'PickerField',
        'PopupMenu',
        'Radio',
        'Select',
        'Slider',
        'Switch',
        'Table',
        'Tabs',
        'Tag',
        'TimePicker',
        'Tooltip',
        'Tree',
      };
      expect(names.where(implementations.contains), isEmpty);
    }
  });
}
