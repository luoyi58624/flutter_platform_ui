import 'package:core_widgets/base_widgets.dart' show SliderThemeData;
import 'package:core_widgets/base_widgets.dart'
    show
        ButtonThemeData,
        Components,
        IconButtonThemeData,
        RadioThemeData,
        SwitchThemeData,
        ThemeType,
        Tokens,
        transparent;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components/basic/button/index.dart' show WinButtonState;
import '../components/basic/button_group/index.dart' show WinButtonGroupState;
import '../components/basic/command/index.dart' show WinTooltipState;
import '../components/basic/group_box/index.dart' show WinGroupBoxState;
import '../components/basic/icon_button/index.dart' show WinIconButtonState;
import '../components/data/details/index.dart' show WinTableState;
import '../components/data/list_item/index.dart' show WinListTileState;
import '../components/data/person_picture/index.dart' show WinBadgeState;
import '../components/data/progress/index.dart' show WinProgressState;
import '../components/data/tree/index.dart' show WinTreeState;
import '../components/form/combo_box/index.dart' show WinSelectState;
import '../components/form/date_time_picker/index.dart' show WinDatePickerState, WinTimePickerState, WinPickerThemeData;
import '../components/form/input/index.dart' show WinInputState, WinInputThemeData;
import '../components/form/number_box/index.dart' show WinInputNumberState;
import '../components/form/slider/index.dart' show WinSliderState;
import '../components/form/toggle/index.dart' show WinSwitchState, WinCheckboxState, WinRadioState;
import '../components/navigation/tabs/index.dart' show WinTabsState;
import '../menus/menu/index.dart'
    show WinSelectionStyle, WinMenuBarState, WinMenuState, WinPopupMenuState, WinContextMenuState;

part 'win7.dart';
part 'win10.dart';

/// 只关闭框内直接子视口的浮动条；滚动行中的编辑器仍按自己的样式工作。
class FrameScope extends InheritedWidget {
  const FrameScope({super.key, required this.owner, required this.outer, required super.child});
  final BuildContext owner;
  final ScrollState? outer;

  /// 识别框内的首层视口。固定装饰中的列表或 SDK Scrollable 也会送达 depth 0 的通知。
  static ScrollState? source(BuildContext owner, ScrollMetricsNotification n) {
    final context = n.context;
    if (n.depth != 0 || !context.mounted) return null;
    final scope = context.getInheritedWidgetOfExactType<FrameScope>();
    if (scope == null || scope.owner != owner) return null;
    final state = Scroll.maybeOf(context);
    if (state == null || !state.mounted || state == scope.outer || Scroll.maybeOf(state.context) != scope.outer) {
      return null;
    }
    if (context.findAncestorStateOfType<ScrollableState>() !=
        state.context.findAncestorStateOfType<ScrollableState>()) {
      return null;
    }
    return state;
  }

  static bool hosts(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FrameScope>();
    if (scope == null) return false;
    // 单轴预设由视口内的 Builder 调用，判断父层时须从 Scroll 自身向外找。
    final host = context.widget is Builder ? Scroll.maybeOf(context)?.context : null;
    return scope.outer == Scroll.maybeOf(host ?? context);
  }

  @override
  bool updateShouldNotify(FrameScope oldWidget) => outer != oldWidget.outer;
}

/// 局部启用 Windows 10 应用样式，例如“设置”中的 32 像素表单和 20 像素勾选框。
/// 亮度、强调色和事件仍由外层 [WinComponents] 提供。移出该区域即恢复紧凑桌面控件。
class WinFluent extends InheritedTheme {
  const WinFluent({super.key, required super.child, this.enabled = true});

  /// 在现代页面的嵌入式工具栏内可显式恢复经典布局。
  final bool enabled;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<WinFluent>()?.enabled ?? false;

  @override
  InheritedElement createElement() => _WinFluentElement(this);

  @override
  Widget wrap(BuildContext context, Widget child) => WinFluent(enabled: enabled, child: child);

  @override
  bool updateShouldNotify(WinFluent oldWidget) => oldWidget.enabled != enabled;
}

/// Built-in calendar, picker and dialog labels. Explicit widget labels take priority.
enum WinLabels {
  chinese,
  english;

  /// Monday first. Calendar views rotate these for the requested start of week.
  List<String> get weekdays => this == english
      ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
      : const ['一', '二', '三', '四', '五', '六', '日'];

  /// Short label for the month grid.
  String month(int number) => this == english
      ? const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][number - 1]
      : '$number 月';

  /// Full date for the active cell and accessibility announcements.
  String date(DateTime value) => this == english
      ? '${month(value.month)} ${value.day}, ${value.year}'
      : '${value.year}年${value.month}月${value.day}日';
}

/// 在 main 中通过 [Components.instance] 设置的 Windows 预设，默认使用 Windows 10 桌面样式。
@immutable
class WinComponents extends Components {
  @override
  WinButtonState createButtonState() => .new();

  @override
  WinButtonGroupState<D> createButtonGroupState<D>() => .new();

  @override
  WinIconButtonState createIconButtonState() => .new();

  @override
  WinSwitchState createSwitchState() => .new();

  @override
  WinCheckboxState<T> createCheckboxState<T>() => .new();

  @override
  WinRadioState<T> createRadioState<T>() => .new();

  @override
  WinInputState createInputState() => .new();

  @override
  WinMenuBarState createMenuBarState() => .new();

  @override
  WinProgressState createProgressState() => .new();

  @override
  WinContextMenuState createContextMenuState() => .new();

  @override
  WinPopupMenuState createPopupMenuState() => .new();

  @override
  WinMenuState createMenuState() => .new();

  @override
  WinTooltipState createTooltipState() => .new();

  @override
  WinTabsState<T> createTabsState<T>() => .new();

  @override
  WinTableState createTableState() => .new();

  @override
  WinTreeState createTreeState() => .new();

  @override
  WinListTileState createListTileState() => .new();

  @override
  WinGroupBoxState createGroupBoxState() => .new();

  @override
  WinBadgeState createBadgeState() => .new();

  @override
  WinTimePickerState createTimePickerState() => .new();

  @override
  WinDatePickerState createDatePickerState() => .new();

  @override
  WinInputNumberState createInputNumberState() => .new();

  @override
  WinSelectState<T> createSelectState<T extends Object>() => .new();

  @override
  WinSliderState<D> createSliderState<D>() => .new();

  const WinComponents({
    this.win7 = false,
    this.accent,
    this.accentTitleBar = false,
    this.caretStyle,
    this.labels = .chinese,
  });

  /// Labels for the calendar, picker panels and dialog actions in this subtree.
  final WinLabels labels;

  /// Win32 直角边线和相邻色块。四边按视图的物理像素取整，线宽 1 即一个物理像素。
  /// 不移动文字或命中区域，适合工具栏、表头和分隔线；圆角、斜线不要关闭抗锯齿。
  static const nativeLines = StyleOptions(snapDecoration: true, physicalPixels: true, isAntiAlias: false);

  /// 与经典输入框共用的单像素外框。内容、命中区域跟随左上角一起吸附，
  /// 适合在只读视图和编辑控件之间切换；只对齐装饰、不移动内容时使用 [nativeLines]。
  static const nativeEdges = StyleOptions(pixelSnap: true, physicalPixels: true);

  /// 使用 Aero 表面、经典菜单图标栏和圆角控件。
  final bool win7;

  /// 可选的个性化强调色，未设置时仍按亮度与版本选择预设。
  final Color? accent;

  /// 激活的窗口是否在标题栏使用强调色。非活动窗口保持中性以标识前后关系。
  final bool accentTitleBar;

  /// 当前作用域内的插入光标预设。单个文本框指定的颜色、宽度或闪烁配置优先。
  final CaretStyle? caretStyle;

  /// 桌面偏好包含大量与外观无关的开关。等值预设不必让所有依赖控件重建。
  /// 子类可增加自己的预设，不能只比较这里的字段，否则会吞掉子类的变化。
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      runtimeType == WinComponents &&
          other is WinComponents &&
          other.runtimeType == WinComponents &&
          labels == other.labels &&
          win7 == other.win7 &&
          accent == other.accent &&
          accentTitleBar == other.accentTitleBar &&
          caretStyle == other.caretStyle;

  @override
  int get hashCode => Object.hash(runtimeType, win7, accent, accentTitleBar, caretStyle, labels);

  /// 右键编辑命令使用桌面面板。触摸菜单、选区手柄与放大镜仍由选区宿主决定。
  @override
  SelectionStyle get selectionStyle => const WinSelectionStyle();

  /// 经典列表使用独立的滚动框；普通滚动区域仍保留浮动条，不遮挡固定列。
  @override
  ScrollbarBuilder get scrollbarBuilder =>
      (context) => FrameScope.hosts(context)
      ? const NoScrollbar()
      : WinFluent.of(context)
      ? const DesktopScrollbar(radius: 0, crossAxisMargin: 2, thickness: 2, activeThickness: 8)
      : const DesktopScrollbar(radius: 0, crossAxisMargin: 1, thickness: 7, activeThickness: 10);

  @override
  Style get style => win7 ? _win7 : _win10;

  ButtonThemeData get _button => .new(
    minWidth: 92,
    minHeight: 24,
    blockMinHeight: 24,
    rounded: win7 ? 3 : 0,
    fontSize: win7 ? 13 : 12,
    fontWeight: .normal,
    iconSize: 14,
    // Aero 的表面由渐变绘制，不叠加纯色底。
    bgColor: win7 ? transparent : const .new(0xffe1e1e1),
    borderWidth: 1,
    borderColor: win7 ? const .new(0xff898989) : const .new(0xffadadad),
    padding: const .symmetric(horizontal: 12, vertical: 3),
  );

  ButtonThemeData get _darkButton =>
      .new(bgColor: win7 ? transparent : const .new(0xff333333), borderColor: const .new(0xff777777));

  IconButtonThemeData get _iconButton => .new(size: 24, iconSize: 16, rounded: win7 ? 3 : 0);

  static const _choice = Style(minWidth: 0, minHeight: 24);
  static const _radio = RadioThemeData(size: 13, style: _choice, spacing: 8);

  // Win10 经典指针的物理像素尺寸按设备比例在渲染时确定。
  SliderThemeData get _slider => .new(
    height: win7 ? 32 : 24,
    trackHeight: win7 ? 4 : 2,
    thumbSize: win7 ? const .square(24) : null,
    settleDuration: win7 ? const .new(milliseconds: 80) : .zero,
  );

  SwitchThemeData get _switch => .new(
    style: _choice,
    trackStyle: .new(width: 40, height: win7 ? 24 : 22, padding: const .symmetric(horizontal: 4)),
    thumbStyle: .new(width: win7 ? 16 : 14, height: 14),
  );

  Style _palette({required double font, required Color primary, Style? selection}) => .new(
    onSelection: selection,
    vars: {
      #win7: win7,
      #accentTitleBar: accentTitleBar,
      CaretStyle: ?caretStyle,
      ThemeType.primary: accent ?? primary,
      ThemeType.secondary: const Color(0xff767676),
      ThemeType.success: const Color(0xff0f7b0f),
      ThemeType.info: accent ?? primary,
      ThemeType.warning: const Color(0xff935700),
      ThemeType.error: const Color(0xffc42b1c),
      Tokens.bgColor: const Color(0xfff0f0f0),
      Tokens.cardColor: const Color(0xffffffff),
      Tokens.dividerColor: const Color(0x18000000),
      Tokens.text: Style(fontSize: font, color: const .new(0xff161616), iconColor: const .new(0xff242424)),

      Tokens.h1: const Style(fontSize: 46, fontWeight: .w300),
      Tokens.h2: const Style(fontSize: 34, fontWeight: .w300),
      Tokens.h3: const Style(fontSize: 24, fontWeight: .w600),
      Tokens.h4: const Style(fontSize: 20, fontWeight: .w600),
      Tokens.h5: const Style(fontSize: 18, fontWeight: .w600),
      Tokens.h6: const Style(fontSize: 16, fontWeight: .w600),
      Tokens.p: const Style(lineHeight: 1.5),
      Tokens.mark: const Style(textBackgroundColor: .new(0x66ffd54a)),
      Tokens.small: Style(fontSize: font - 2),
      Tokens.code: const Style(fontFamily: 'Consolas', textBackgroundColor: .new(0x1a808080)),
      Tokens.kbd: const Style(
        fontFamily: 'Consolas',
        fontSize: 13,
        padding: .symmetric(horizontal: 5, vertical: 1),
        bgColor: .new(0x1a808080),
        border: .all(borderColor: .new(0x77808080)),
        borderRadius: .all(.circular(2)),
      ),
      Tokens.button: _button,
      Tokens.iconButton: _iconButton,
      Tokens.tabs: const Style(minWidth: 30, maxWidth: 288),
      Tokens.input: const WinInputThemeData(),
      Tokens.picker: const WinPickerThemeData(),
      Tokens.checkbox: _choice,
      Tokens.radio: _radio,
      Tokens.slider: _slider,
      Tokens.switchControl: _switch,
    },
    onDark: .new(
      vars: {
        ThemeType.primary: accent ?? const Color(0xff60cdff),
        ThemeType.secondary: const Color(0xff999999),
        ThemeType.success: const Color(0xff6ccb5f),
        ThemeType.info: accent ?? const Color(0xff60cdff),
        ThemeType.warning: const Color(0xfffce100),
        ThemeType.error: const Color(0xffff99a4),
        Tokens.bgColor: const Color(0xff202020),
        Tokens.cardColor: const Color(0xff2b2b2b),
        Tokens.dividerColor: const Color(0x24ffffff),
        Tokens.text: const Style(color: .new(0xfff5f5f5), iconColor: .new(0xfff1f2f3)),
        Tokens.button: _darkButton,
      },
    ),
  );
}
