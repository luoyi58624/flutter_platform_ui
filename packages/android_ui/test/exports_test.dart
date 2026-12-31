import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/components/basic/button/index.dart' show AndroidButtonState;

void main() {
  test('公共 Button 在 Android 应用中每次创建独立的 AndroidButtonState', () {
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = const AndroidComponents();
    const button = Button(variant: .outline, type: .primary);
    final first = button.createState();
    expect(first, isA<AndroidButtonState>());
    expect(button.createState(), isNot(same(first)));
  });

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
    // 公共 Button 已通过 Components 分派，不再是需要隐藏的另一份实现。
    expect(const Button(), isNot(isA<Div>()));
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
