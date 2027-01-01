import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show SelectionStyle, Style;
import 'package:flutter/foundation.dart' show internal;

import '../basic/badge/badge.dart' show BadgeState;
import '../basic/button/button.dart' show ButtonState, ButtonThemeData;
import '../basic/button/default.dart' show DefaultButtonState;
import '../basic/button_group/button_group.dart' show ButtonGroupState;
import '../basic/button_group/default.dart' show DefaultButtonGroupState;
import '../basic/card/card.dart' show CardState;
import '../basic/divider/divider.dart' show DividerState;
import '../basic/group_box/group_box.dart' show GroupBoxState;
import '../basic/icon_button/default.dart' show DefaultIconButtonState;
import '../basic/icon_button/icon_button.dart' show IconButtonState, IconButtonThemeData;
import '../basic/tag/index.dart' show TagState;
import '../data/list_tile/index.dart' show ListTileState;
import '../data/table/index.dart' show TableState;
import '../data/tree/index.dart' show TreeState;
import '../forms/checkbox/checkbox.dart' show CheckboxState;
import '../forms/checkbox/default.dart' show DefaultCheckboxState;
import '../forms/form/form.dart' show DefaultFormItemState, FormItemState, FormState;
import '../forms/input/index.dart' show InputNumberState, InputState;
import '../forms/picker/date_picker.dart' show DatePickerState;
import '../forms/picker/picker.dart' show PickerState;
import '../forms/picker/time_picker.dart' show TimePickerState;
import '../forms/radio/default.dart' show DefaultRadioState;
import '../forms/radio/radio.dart' show RadioState, RadioThemeData;
import '../forms/select/select.dart' show SelectState;
import '../forms/slider/default.dart' show DefaultSliderState;
import '../forms/slider/slider.dart' show SliderState, SliderThemeData;
import '../forms/switch/default.dart' show DefaultSwitchState;
import '../forms/switch/switch.dart' show SwitchState, SwitchThemeData;
import '../navigation/layout/index.dart' show BottomTabBarState, AppBarState;
import '../overlays/context_menu.dart' show ContextMenuState;
import '../overlays/dialog/dialog.dart' show DialogState;
import '../overlays/menu_bar/menu_bar.dart' show MenuBarState;
import '../overlays/popup_menu.dart' show PopupMenuState;
import '../overlays/tooltip/tooltip.dart' show TooltipState;
import '../navigation/tabs/tabs.dart' show TabsState;
import 'theme.dart' show ThemeType, Tokens;

/// App 应用的全局组件实现，由 [instance] 持有全局唯一当前 UI 设计，若要替换自己的设计，可以执行：
/// ```dart
/// class MyComponents extends Components {}
///
/// void main(){
///   Components.instance = MyComponents();
/// }
/// ```
///
/// 之所以这样设计，只为了一件事：保持简单性，几乎所有的正经 App 都遵守一套主题风格，通过 Provider 注入主题的方式对使用者来说没有区别，
/// 但对于组件实现来说，二者区别很大，不依赖 context 可以让你轻松实现多态，例如：
/// ```dart
/// Button(child: 'hello');
///
/// // 切换不同的平台实现，你不需要更改上层使用
/// Components.instance = AndroidComponents();
/// Components.instance = IosComponents();
/// ```
///
/// 对于上层业务来说，用户不需要指定 AndroidButton、IosButton 等命名，Button 在面向对象的设计中，它就是相当于接口，
/// 现在你可能会有一个疑虑，Button 的参数那么少，不同平台的组件所需的参数不一样怎么办？
/// 1. 如果你是使用者，有需求只能自己封装；
/// 2. 如果你是定制组件库，若不打算兼容 Button 这个接口，你可以 class MyButton extends Button，随便扩充参数；
/// 3. 若你希望继续兼容 Button 的公开接口的用法，可以选择在 [style] 的 vars 注入自己的私有配置，然后在 State 实现它们；
///
/// 从技术性、易用性、合理性角度上看，第二点是最优解，想象一下 web 提供的 button 标签，你是不是要对它进行二次封装？
/// 将 [Components] 提供的组件当作原生标签你就不会有这些疑问了。
@immutable
class Components {
  const Components();

  /// 在 main 中选择应用实现。赋值不会重建已挂载的组件。
  static Components instance = const .new();

  // 只属于基础实现。各端独立指定交互区，组件内部不再猜测是否传了 style。
  static const _choice = Style(
    minWidth: 32,
    minHeight: 32,
    widthFactor: 1,
    heightFactor: 1,
    alignment: .center,
    borderRadius: .all(.circular(6)),
    userSelect: .none,
    cursor: SystemMouseCursors.click,
    onHover: .new(bgColor: .new(0x102861dd)),
    onTap: .new(bgColor: .new(0x202861dd)),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
  );

  /// 根样式。覆写时可用 `super.style.merge(...)` 保留默认变量和暗色覆盖。
  Style get style => const .new(
    vars: {
      ThemeType.primary: Color(0xff409eff),
      ThemeType.secondary: Color(0xff409eff),
      ThemeType.success: Color(0xff67c23a),
      ThemeType.info: Color(0xff909399),
      ThemeType.warning: Color(0xffe6a23c),
      ThemeType.error: Color(0xfff56c6c),
      Tokens.bgColor: Color(0xfffafafa),
      Tokens.cardColor: Color(0xffffffff),
      Tokens.dividerColor: Color(0x18000000),
      Tokens.text: Style(
        fontSize: 16,
        fontWeight: .normal,
        color: .new(0xff242424),
        iconSize: 24,
        iconColor: .new(0xff242424),
      ),
      Tokens.h1: Style(fontSize: 28, fontWeight: .bold),
      Tokens.h2: Style(fontSize: 24, fontWeight: .bold),
      Tokens.h3: Style(fontSize: 20, fontWeight: .bold),
      Tokens.h4: Style(fontSize: 18, fontWeight: .bold),
      Tokens.h5: Style(fontSize: 16, fontWeight: .bold),
      Tokens.h6: Style(fontSize: 14, fontWeight: .bold),
      Tokens.p: Style(lineHeight: 1.6),
      Tokens.mark: Style(textBackgroundColor: .new(0x66ffce45)),
      Tokens.small: Style(fontSize: 13),
      Tokens.code: Style(fontFamily: 'monospace', textBackgroundColor: .new(0x1a64748b)),
      Tokens.kbd: Style(
        fontFamily: 'monospace',
        fontSize: 13,
        padding: .symmetric(horizontal: 5, vertical: 1),
        bgColor: .new(0x1a64748b),
        border: .all(borderColor: .new(0x6664748b)),
        borderRadius: .all(.circular(4)),
      ),
      Tokens.button: ButtonThemeData(
        minWidth: 64,
        minHeight: 40,
        blockMinHeight: 48,
        rounded: 6,
        fontSize: 15,
        iconSize: 16,
        borderWidth: 1,
        bgColor: Color(0xfff5f5f5),
        padding: .symmetric(vertical: 6, horizontal: 16),
      ),
      Tokens.iconButton: IconButtonThemeData(size: 36, iconSize: 20, rounded: 6),
      Tokens.tabs: Style(
        minWidth: 80,
        minHeight: 40,
        borderRadius: .all(.circular(6)),
        onSelected: .new(color: .new(0xff2861dd), bgColor: .new(0xfff4f7fc)),
        onHover: .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd)),
        onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: -2, outlineColor: .new(0xff2861dd))),
        onDisabled: .new(opacity: .4),
      ),
      Tokens.checkbox: _choice,
      Tokens.radio: RadioThemeData(size: 16, style: .new(minWidth: 32, minHeight: 32), spacing: 8),
      Tokens.slider: SliderThemeData(thumbSize: .square(20), height: 44, trackHeight: 4),
      Tokens.switchControl: SwitchThemeData(
        style: _choice,
        trackStyle: .new(
          width: 40,
          height: 22,
          padding: .all(3),
          borderRadius: .all(.circular(11)),
          bgColor: .new(0xff78869b),
          onSelected: .new(bgColor: .new(0xff2861dd)),
        ),
        thumbStyle: .new(width: 16, height: 16, borderRadius: .all(.circular(8)), bgColor: .new(0xffffffff)),
      ),
    },
    onDark: .new(
      vars: {
        Tokens.bgColor: Color(0xff303438),
        Tokens.cardColor: Color(0xff3a3e42),
        Tokens.dividerColor: Color(0x24ffffff),
        Tokens.text: Style(color: .new(0xfff1f2f3), iconColor: .new(0xfff1f2f3)),
      },
    ),
  );

  /// 默认跟随目标平台。覆写可为应用指定图标集。
  PlatformIcons get icons => .current;

  /// 每次挂载创建一个新按钮状态。品牌子类覆盖此方法，不转发配置。
  ButtonState createButtonState() => DefaultButtonState();

  /// 每个按钮组独立维护绑定值和焦点，平台只创建对应类型的状态。
  ButtonGroupState<D> createButtonGroupState<D>() => DefaultButtonGroupState<D>();

  /// 每次挂载创建独立的图标按钮状态。
  IconButtonState createIconButtonState() => DefaultIconButtonState();

  /// 每个表单独立持有字段注册和校验结果。
  FormState createFormState() => FormState();

  /// 表单项自行布局标签和错误，不在平台外面重复包一层。
  FormItemState createFormItemState() => DefaultFormItemState();

  /// 使用当前设计的输入框，文档、焦点和选区始终由这一份状态管理。
  InputState createInputState() => InputState();

  /// 选区宿主负责定位，平台只决定工具条外观与更多面板的操作方式。
  FloatingToolbarState createFloatingToolbarState() => .new();

  /// 共用顶层命令索引、互斥弹层与菜单键盘导航。
  MenuBarState createMenuBarState() => .new();

  /// 共用菜单数据和开启条件，平台保留自己的焦点与过渡。
  ContextMenuState createContextMenuState() => .new();

  /// 共用菜单数据和开启条件，平台保留自己的焦点与过渡。
  PopupMenuState createPopupMenuState() => .new();

  /// 下拉列表保留编辑焦点，只按设计预设选取进退过渡。
  @internal
  PopupTransition? get dropdownTransition => null;

  /// 确定进度、缓冲和等待模式共用同一时钟。
  ProgressState createProgressState() => .new();

  /// 菜单共用层级、焦点与命令分发，各端只提供呈现和输入习惯。
  MenuState createMenuState() => .new();

  /// 所有面板共用滚动、焦点、键盘及标题语义。
  DialogState createDialogState() => .new();

  /// push 之前仅确定路由默认值，不提前创建或挂载面板。宽度在布局时按最新视口计算。
  @internal
  ({Color modalColor, EdgeInsets insetPadding, double Function(Size)? maxWidth}) modalDefaults(BuildContext context) =>
      (modalColor: const .new(0x99000000), insetPadding: const .all(10), maxWidth: null);

  /// 抽屉在打开处解析平台预设；通用面板仍在路由内读取继承样式。
  @internal
  Style? drawerStyle(BuildContext context, AxisDirection placement, Style? style, Color scrim) => style;

  /// 提示的触发和布局共用，面板外观由平台决定。
  TooltipState createTooltipState() => .new();

  /// 顶栏共用路由、安全区和正文滚动响应。
  AppBarState createAppBarState() => .new();

  /// 共享底栏安全区和激活规则。
  BottomTabBarState createBottomTabBarState() => .new();

  /// 页签共用模型、键盘与翻页，只替换标题和轨道。
  TabsState<T> createTabsState<T>() => .new();

  /// 表格视口、选择和列操作共用；各端按平台绘制内置控件。
  TableState createTableState() => .new();

  /// 树的输入、可见行与控制器共用，平台仅选择外观与默认手势。
  TreeState createTreeState() => .new();

  /// 标签的选择、关闭和键盘移焦由公共状态统一处理。
  TagState createTagState() => .new();

  /// 创建卡面状态，保留独立的区域与正文语义。
  CardState createCardState() => .new();

  /// 列表行的布局、点击和读屏激活在所有平台共用。
  ListTileState createListTileState() => .new();

  /// 标题和正文共用语义边界，平台决定标题与边线的布局。
  GroupBoxState createGroupBoxState() => .new();

  /// 分隔线共用布局，线宽、间距和颜色按设计选取。
  DividerState createDividerState() => .new();

  /// 计数、圆点与定位共享，只覆盖平台默认色和零值策略。
  BadgeState createBadgeState() => .new();

  /// 按当前设计展示时间草稿，字段本身负责确认与取消。
  TimePickerState createTimePickerState() => .new();

  /// 按当前设计展示日期草稿，字段本身负责确认与取消。
  DatePickerState createDatePickerState() => .new();

  /// 各端共用级联解析与值模型，滚轮的表现由当前平台决定。
  PickerState<T> createPickerState<T extends Object>() => .new();

  /// 各端共用数值草稿、校验、步进和表单提交。
  InputNumberState createInputNumberState() => InputNumberState();

  /// 选择、过滤、键盘与表单绑定在各端共用。
  SelectState<T> createSelectState<T extends Object>() => .new();

  /// 创建开关状态，平台共用表单、拖动和异步确认逻辑。
  SwitchState createSwitchState() => DefaultSwitchState();

  /// 创建复选框状态，分组绑定与独立切换共用同一个交互节点。
  CheckboxState<T> createCheckboxState<T>() => DefaultCheckboxState<T>();

  /// 创建单选框状态，分组绑定与独立切换共用同一个交互节点。
  RadioState<T> createRadioState<T>() => DefaultRadioState<T>();

  /// 单值和区间滑块共用同一套手势、键盘和表单绑定。
  SliderState<D> createSliderState<D>() => DefaultSliderState<D>();

  /// 应用默认的选区样式。
  SelectionStyle get selectionStyle => const .new();

  /// 应用默认的滚动物理。局部指定 physics 优先，平台取自当前滚动区的 ScrollBehavior。
  ScrollPhysics scrollPhysics(TargetPlatform platform) => switch (platform) {
    .android || .fuchsia => .clamp,
    .macOS => const BounceScrollPhysics(fast: true),
    _ => .bounce,
  };

  /// 硬边界的画面效果。默认直接使用 Flutter 的拉伸组件，返回 null 不安装效果。
  Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  get overscrollBuilder => StretchEffect.new;

  /// 列表未指定滚动条时，按当前滚动行为的平台选择默认滚动条。返回 [NoScrollbar] 可关闭。
  ScrollbarBuilder get scrollbarBuilder => (context) {
    // Scroll 在本层作用域内构建预设；双轴和编辑器用自身 context，不能继承外层单轴的覆盖。
    final host = context.widget is Builder ? Scroll.maybeOf(context) : null;
    final behavior = host?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidScrollbar(),
      .iOS => const IosScrollbar(),
      _ => const DesktopScrollbar(),
    };
  };

  /// 按平台选择可共享的刷新配置。主动操作使用本层 [ScrollState.showRefresh] 和 [ScrollState.closeRefresh]。
  RefresherBuilder get refresherBuilder => (context) {
    final host = context.widget is Builder ? Scroll.maybeOf(context) : null;
    final behavior = host?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  };
}
