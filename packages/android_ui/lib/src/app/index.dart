import 'package:core_widgets/base_widgets.dart'
    show
        AppBarThemeData,
        ButtonThemeData,
        Components,
        Form,
        FormItem,
        FormItemThemeData,
        GroupBoxThemeData,
        IconButtonThemeData,
        PickerThemeData,
        RadioThemeData,
        SliderThemeData,
        SwitchThemeData,
        TokenExt,
        ThemeType,
        Tokens,
        TooltipThemeData,
        white,
        black;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart' show AxisDirectionExt, ColorExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import '../commons/color.dart';
import '../commons/contrast.dart';
import '../commons/shadow.dart';
import '../components/basic/button/index.dart' show AndroidButtonState;
import '../components/basic/button_group/index.dart' show AndroidButtonGroupState;
import '../components/basic/card/index.dart' show AndroidCardState;
import '../components/basic/divider/index.dart' show AndroidDividerState;
import '../components/basic/icon/index.dart';
import '../components/basic/icon_button/index.dart' show AndroidIconButtonState, AndroidIconButtonThemeData;
import '../components/data/list_tile/index.dart' show AndroidListTileState;
import '../components/data/menu/index.dart' show AndroidMenuState;
import '../components/data/progress/index.dart' show AndroidProgressState;
import '../components/data/table/index.dart' show AndroidTableState;
import '../components/data/tag/index.dart' show AndroidTagState;
import '../components/data/tree/index.dart' show AndroidTreeState;
import '../components/desktop/group_box/index.dart' show AndroidGroupBoxState;
import '../components/desktop/menu_bar/index.dart' show AndroidMenuBarState;
import '../components/feedback/dialog/index.dart' show AndroidDialogState;
import '../components/feedback/popup_menu/index.dart' show AndroidPopupMenuState, AndroidContextMenuState;
import '../components/feedback/tooltip/index.dart' show AndroidTooltipState;
import '../components/form/checkbox/index.dart' show AndroidCheckboxState;
import '../components/form/date_picker/index.dart' show AndroidDatePickerState;
import '../components/form/form_item/index.dart' show AndroidFormItemState;
import '../components/form/input/index.dart' show AndroidInputState, AndroidInputThemeData;
import '../components/form/input_number/index.dart' show AndroidInputNumberState;
import '../components/form/radio/index.dart' show AndroidRadioState;
import '../components/form/select/index.dart' show AndroidSelectState;
import '../components/form/slider/index.dart' show AndroidSliderState;
import '../components/form/switch/index.dart' show AndroidSwitchState;
import '../components/form/time_picker/index.dart' show AndroidTimePickerState;
import '../components/layout/app_bar/index.dart' show AndroidAppBarState, AndroidAppBarThemeData;
import '../components/layout/bottom_tab_bar/index.dart' show AndroidBottomTabBarState;
import '../components/mobile/floating_toolbar/index.dart' show AndroidFloatingToolbarState;
import '../components/mobile/picker/index.dart' show AndroidPickerState;
import '../components/navigation/tabs/index.dart' show AndroidTabsState;
import '../selection/menus.dart';

part 'm2.dart';
part 'm3.dart';

// 两版单选、复选和开关都保留至少 48 的热区，指示器分别由版本文件绘制。
const _choice = Style(
  minWidth: 48,
  minHeight: 48,
  widthFactor: 1,
  heightFactor: 1,
  alignment: .center,
  clipBehavior: .none,
  userSelect: .none,
  cursor: SystemMouseCursors.click,
  onDisabled: .new(cursor: SystemMouseCursors.forbidden),
);

/// Android 组件使用的 Material 设计版本，与设备系统版本无关。
enum AndroidVersion {
  /// 当前默认外观。
  m2,

  /// Material 3，使用分层表面色、圆形按钮与选中指示器。
  m3,
}

/// 仅供品牌内部需要更换布局或绘制方式的控件使用。普通样式直接读取公共 token。
extension AndroidDesign on BuildContext {
  /// 异类变量会整项替换。局部只提供公共主题时，从当前版本补回 Material 的反馈尺寸。
  AndroidIconButtonThemeData iconButtonTheme(IconButtonThemeData theme) {
    final preset = (useM3 ? _m3Style : _m2Style).vars![Tokens.iconButton] as AndroidIconButtonThemeData;
    return identical(theme, preset) ? preset : preset.merge(theme);
  }

  /// 普通主题可只声明标题或背景，阴影和遮罩仍取当前版本。
  AndroidAppBarThemeData appBarTheme(AppBarThemeData theme) {
    final preset = (useM3 ? _m3Style : _m2Style).vars![Tokens.appBar] as AndroidAppBarThemeData;
    return identical(theme, preset) ? preset : preset.merge(theme);
  }

  bool get useM3 {
    // 版本只影响外观。通过既有样式变量让 const 子节点和正在播放的波纹收到版本变化。
    final version = StyleContext(this).getVar<AndroidVersion>(AndroidVersion);
    if (version != null) return version == .m3;
    final components = Components.instance;
    return components is AndroidComponents && components.version == .m3;
  }
}

/// 安装品牌配色、图标和选区工具栏。滚动条与刷新器继续按当前平台选择。
class AndroidComponents extends Components {
  @override
  AndroidButtonState createButtonState() => .new();

  @override
  AndroidButtonGroupState<D> createButtonGroupState<D>() => .new();

  @override
  AndroidIconButtonState createIconButtonState() => .new();

  @override
  AndroidFormItemState createFormItemState() => .new();

  @override
  AndroidSwitchState createSwitchState() => .new();

  @override
  AndroidCheckboxState<T> createCheckboxState<T>() => .new();

  @override
  AndroidRadioState<T> createRadioState<T>() => .new();

  @override
  AndroidInputState createInputState() => .new();

  @override
  AndroidFloatingToolbarState createFloatingToolbarState() => .new();

  @override
  AndroidMenuBarState createMenuBarState() => .new();

  @override
  AndroidProgressState createProgressState() => .new();

  @override
  AndroidContextMenuState createContextMenuState() => .new();

  @override
  AndroidPopupMenuState createPopupMenuState() => .new();

  @internal
  @override
  PopupTransition get dropdownTransition => const .connected();

  @override
  AndroidMenuState createMenuState() => .new();

  @override
  AndroidDialogState createDialogState() => .new();

  @internal
  @override
  ({Color modalColor, EdgeInsets insetPadding, double Function(Size)? maxWidth}) modalDefaults(BuildContext context) =>
      context.useM3
      ? (modalColor: const .new(0x52000000), insetPadding: const .all(24), maxWidth: null)
      : (
          modalColor: const .new(0x99000000),
          insetPadding: const .all(10),
          maxWidth: (size) => (size.width * (size.width > size.height ? .65 : .95) - 20).clamp(0.0, 560.0),
        );

  /// 左右面板给页面保留 56 像素；M3 只在远离停靠边的位置绘制圆角。
  @internal
  @override
  Style drawerStyle(BuildContext context, AxisDirection placement, Style? style, Color scrim) {
    final m3 = context.useM3;
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.drawer, style)?.resolveEnvironment(context);
    final side = placement.isHorizontal;
    final bg = local?.bgColor ?? (m3 && !side ? vars.surfaceContainer : vars.cardColor);
    final surface = Color.alphaBlend(bg, Color.alphaBlend(scrim, vars.currentBgColor));
    final ink =
        local?.color ??
        (m3
            ? AndroidContrast.readableInk(vars.textColor, surface)
            : AndroidContrast.prefersBlack(surface.computeLuminance())
            ? black
            : white);
    final screen = MediaQuery.of(context);
    const corner = Radius.circular(16);
    const sheet = Radius.circular(28);
    return Style(
      width: side ? (screen.size.width - screen.viewInsets.horizontal - 56).clamp(0.0, m3 ? 360.0 : 340.0) : '100%',
      height: side ? '100%' : '90%',
      maxWidth: side ? null : 640,
      borderRadius: !m3
          ? null
          : switch (placement) {
              .left => const BorderRadius.horizontal(right: corner),
              .right => const BorderRadius.horizontal(left: corner),
              .up => const .vertical(bottom: sheet),
              .down => const .vertical(top: sheet),
            },
      clipBehavior: .antiAlias,
      bgColor: bg,
      color: ink,
      iconColor: m3 ? local?.color ?? vars.iconColor : ink,
      boxShadow: m3 ? null : AndroidShadow.drawer,
      vars: {Tokens.currentColor: ink, Tokens.currentBgColor: surface},
    ).merge(local);
  }

  @override
  AndroidTooltipState createTooltipState() => .new();

  @override
  AndroidAppBarState createAppBarState() => .new();

  @override
  AndroidBottomTabBarState createBottomTabBarState() => .new();

  @override
  AndroidTabsState<T> createTabsState<T>() => .new();

  @override
  AndroidTableState createTableState() => .new();

  @override
  AndroidTreeState createTreeState() => .new();

  @override
  AndroidTagState createTagState() => .new();

  @override
  AndroidCardState createCardState() => .new();

  @override
  AndroidListTileState createListTileState() => .new();

  @override
  AndroidGroupBoxState createGroupBoxState() => .new();

  @override
  AndroidDividerState createDividerState() => .new();

  @override
  AndroidTimePickerState createTimePickerState() => .new();

  @override
  AndroidDatePickerState createDatePickerState() => .new();

  @override
  AndroidPickerState<T> createPickerState<T extends Object>() => .new();

  @override
  AndroidInputNumberState createInputNumberState() => .new();

  @override
  AndroidSelectState<T> createSelectState<T extends Object>() => .new();

  @override
  AndroidSliderState<D> createSliderState<D>() => .new();

  const AndroidComponents({this.version = .m2});

  /// 启动时选择的 Material 设计版本。
  final AndroidVersion version;

  /// WidgetsApp 需要本地化日期、时间等控件时传给 localizationsDelegates。
  /// 这里包含 material_ui 自己的本地化类型，与 Flutter Material 的同名类型不同。
  static const localizationsDelegates = GlobalMaterialLocalizations.delegates;

  @override
  Style get style => switch (version) {
    .m2 => _m2Style,
    .m3 => _m3Style,
  };

  @override
  PlatformIcons get icons => const AndroidPlatformIcons();

  @override
  SelectionStyle get selectionStyle => const AndroidSelectionStyle();
}

/// 为选区工具栏补充系统操作，并在表单报错时给提示首行留出空间。
class AndroidSelectionStyle extends SelectionStyle {
  const AndroidSelectionStyle();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => AndroidSelectionMenus.toolbar;

  @override
  SelectionHandleBuilder? get handleBuilder => _buildHandle;

  /// 水滴以尖端对齐光标。只缩放绘制，不改尺寸、锚点或 44px 热区，
  /// 否则热区会向上移动，拦截用户点击光标旁边的文字。
  SelectionHandleSpec? _buildHandle(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) {
    final handle = super.handleBuilder?.call(context, direction: direction, color: color, stemLength: stemLength);
    // 原生 iOS 选区杆的锚点不在顶部，保留其长度与圆点位置。
    if (handle == null || handle.anchor.dy != 0) return handle;
    final item = FormItem.maybeOf(context);
    if (item == null || item.growForError == false) return handle;
    final prop = item.prop;
    final error =
        item.error ?? (prop == null ? null : Form.maybeOf(context, listen: true, prop: prop)?.errorMessages[prop]);
    var scale = 1.0;
    if (error?.isNotEmpty == true) {
      // 常规与紧凑错误槽顶部各有 4 / 2px 间距，水滴相应限制为 14 / 12px。
      final vars = StyleContext(context);
      final padding = vars.getVar<FormItemThemeData>(Tokens.formItem)?.errorStyle?.padding;
      final gap =
          padding?.resolve(Directionality.of(context)).top ??
          (vars.getVar<AndroidInputThemeData>(Tokens.input)?.compact == true ? 2.0 : 4.0);
      final limit = 10.0 + gap.clamp(0.0, 4.0);
      if (handle.size.height > limit) scale = limit / handle.size.height;
    }
    return (
      size: handle.size,
      anchor: handle.anchor,
      child: IgnorePointer(
        child: Div(
          // 外层选区宿主按原锚点处理命中，缩放只施加在手柄图形上。
          style: .new(
            transform: .scale(scale),
            transformOrigin: Alignment(handle.anchor.dx * 2 / handle.size.width - 1, -1),
          ),
          child: handle.child,
        ),
      ),
    );
  }
}
