import 'package:core_widgets/flutter_widgets.dart';
import 'package:android_ui/android_ui.dart' show Icons;

import 'examples/button.dart';
import 'examples/button_variants.dart';
import 'examples/icon_button.dart';
import 'examples/button_group.dart';
import 'examples/menu.dart';
import 'examples/more_button.dart';
import 'examples/popup_menu.dart';
import 'examples/menu_bar.dart';
import 'examples/dropdown.dart';
import 'examples/input.dart';
import 'examples/input_number.dart';
import 'select_page.dart';
import 'examples/checkbox.dart';
import 'examples/radio.dart';
import 'examples/switch.dart';
import 'examples/switch_states.dart';
import 'examples/slider.dart';
import 'examples/form.dart';
import 'examples/form_item.dart';
import 'examples/picker.dart';
import 'examples/date_picker.dart';
import 'examples/time_picker.dart';
import 'examples/card.dart';
import 'examples/list_tile.dart';
import 'examples/list_settings.dart';
import 'examples/tabs.dart';
import 'examples/tag.dart';
import 'examples/table.dart';
import 'examples/tree.dart';
import 'examples/progress.dart';
import 'examples/navigation.dart';
import 'examples/scroll.dart';
import 'examples/group_box.dart';
import 'examples/drawer.dart';
import 'examples/dialog.dart';
import 'examples/tooltip.dart';
import 'examples/feedback.dart';

/// Stable names double as route IDs in the gallery's widget tests.
class Exhibit {
  const Exhibit(
    this.section,
    this.id,
    this.title,
    this.symbol,
    this.icon,
    this.page, {
    this.extra,
    this.maxWidth = 864,
  });
  final String section;
  final String id;
  final String title;
  final String symbol;
  final IconData icon;
  final Widget page;

  /// 列表等以阅读为主的演示限制行宽，让标题和尾部操作在桌面上仍然容易对应。
  final double maxWidth;

  /// 同一组件的第二个独立演示，单独维护展开状态和源码。
  final ({String id, String title, Widget page})? extra;

  /// 源码来自构建当前示例的同一个文件，不维护第二套字符串。
  String get path => id == 'select' ? 'lib/src/select_page.dart' : 'lib/src/examples/$id.dart';

  static const all = [
    Exhibit(
      '操作',
      'button',
      '按钮',
      'AndroidButton',
      Icons.smart_button,
      ButtonExample(),
      extra: (id: 'button_variants', title: '外观与语义色', page: ButtonVariantsExample()),
    ),
    Exhibit('操作', 'icon_button', '图标按钮', 'AndroidIconButton', Icons.star_outline, IconButtonExample()),
    Exhibit('操作', 'button_group', '按钮组', 'AndroidButtonGroup', Icons.view_week, ButtonGroupExample()),
    Exhibit('操作', 'menu', '命令菜单', 'AndroidMenu', Icons.menu_open, MenuExample(), maxWidth: 768),
    Exhibit('操作', 'more_button', '更多菜单', 'AndroidMoreButton', Icons.more_vert, MoreButtonExample(), maxWidth: 390),
    Exhibit(
      '操作',
      'popup_menu',
      '弹出菜单',
      'AndroidPopupMenu',
      Icons.arrow_drop_down_circle_outlined,
      PopupMenuExample(),
      maxWidth: 600,
    ),
    Exhibit('操作', 'menu_bar', '菜单栏', 'AndroidMenuBar', Icons.web_asset, MenuBarExample(), maxWidth: 600),
    Exhibit('操作', 'dropdown', '下拉面板', 'AndroidDropdown', Icons.arrow_drop_down_circle, DropdownExample()),
    Exhibit('表单', 'input', '输入框', 'AndroidInput', Icons.text_fields, InputExample()),
    Exhibit('表单', 'input_number', '数字输入', 'AndroidInputNumber', Icons.pin, InputNumberExample()),
    Exhibit('表单', 'select', '下拉选择', 'AndroidSelect', Icons.list_alt, SelectExample()),
    Exhibit('表单', 'checkbox', '复选框', 'AndroidCheckbox', Icons.check_box, CheckboxExample()),
    Exhibit('表单', 'radio', '单选框', 'AndroidRadio', Icons.radio_button_checked, RadioExample()),
    Exhibit(
      '表单',
      'switch',
      '开关',
      'AndroidSwitch',
      Icons.toggle_on,
      SwitchExample(),
      extra: (id: 'switch_states', title: '开、关与禁用', page: SwitchStatesExample()),
      maxWidth: 600,
    ),
    Exhibit('表单', 'slider', '滑块', 'AndroidSlider', Icons.tune, SliderExample()),
    Exhibit('表单', 'form', '表单', 'AndroidForm', Icons.assignment, FormExample()),
    Exhibit('表单', 'form_item', '表单项', 'AndroidFormItem', Icons.edit_note, FormItemExample()),
    Exhibit('表单', 'picker', '滚轮选择', 'AndroidPicker', Icons.view_carousel, PickerExample()),
    Exhibit('表单', 'date_picker', '日期选择', 'AndroidDatePicker', Icons.event, DatePickerExample()),
    Exhibit('表单', 'time_picker', '时间选择', 'AndroidTimePicker', Icons.access_time, TimePickerExample()),
    Exhibit('数据展示', 'card', '卡片', 'AndroidCard', Icons.crop_landscape, CardExample()),
    Exhibit(
      '数据展示',
      'list_tile',
      '列表行',
      'AndroidListTile',
      Icons.view_list,
      ListTileExample(),
      maxWidth: 600,
      extra: (id: 'list_settings', title: '行程详情', page: ListSettingsExample()),
    ),
    Exhibit('数据展示', 'tabs', '标签页', 'AndroidTabs', Icons.tab, TabsExample()),
    Exhibit('数据展示', 'tag', '标签', 'AndroidTag', Icons.label_outline, TagExample()),
    Exhibit('数据展示', 'table', '表格', 'AndroidTable', Icons.table_chart, TableExample()),
    Exhibit('数据展示', 'tree', '树形控件', 'AndroidTree', Icons.account_tree, TreeExample()),
    Exhibit('数据展示', 'progress', '进度条', 'AndroidProgress', Icons.donut_large, ProgressExample()),
    Exhibit(
      '布局与反馈',
      'navigation',
      '导航栏',
      'AndroidBottomTabBar',
      Icons.view_carousel,
      NavigationExample(),
      maxWidth: 440,
    ),
    Exhibit('布局与反馈', 'scroll', '滚动', 'Scroll', Icons.swap_vert, ScrollExample(), maxWidth: 600),
    Exhibit('布局与反馈', 'group_box', '分组框', 'AndroidGroupBox', Icons.select_all, GroupBoxExample()),
    Exhibit('布局与反馈', 'drawer', '抽屉', 'AndroidDrawer', Icons.view_sidebar, DrawerExample()),
    Exhibit('布局与反馈', 'dialog', '对话框', 'AndroidDialog', Icons.web_asset, DialogExample()),
    Exhibit('布局与反馈', 'tooltip', '工具提示', 'AndroidTooltip', Icons.info_outline, TooltipExample()),
    Exhibit('布局与反馈', 'feedback', '消息反馈', 'AndroidMessage', Icons.chat_bubble_outline, FeedbackExample()),
  ];

  static Exhibit named(String id) => all.firstWhere((entry) => entry.id == id);
}
