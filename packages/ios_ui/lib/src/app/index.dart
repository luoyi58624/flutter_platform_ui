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
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../menus/menu/index.dart' show IosMenuState, IosPopupMenuState, IosContextMenuState;
import '../menus/popover/index.dart' show IosTooltipState;
import '../components/basic/accessories/index.dart' show IosBadgeState, IosDividerState;
import '../components/basic/button/index.dart' show IosButtonState;
import '../components/basic/button_group/index.dart' show IosButtonGroupState;
import '../components/basic/icon_button/index.dart' show IosIconButtonState;
import '../components/data/list_section/index.dart' show IosListTileState;
import '../components/feedback/progress/index.dart' show IosProgressState;
import '../components/form/choice/index.dart' show IosCheckboxState, IosRadioState;
import '../components/form/form/index.dart' show IosFormItemState, IosFormState;
import '../components/form/picker/index.dart' show IosPickerState, IosPickerThemeData, IosTimePickerState;
import '../components/form/picker_field/index.dart' show IosDatePickerState;
import '../components/form/slider/index.dart' show IosSliderState;
import '../components/form/switch/index.dart' show IosSwitchState;
import '../components/form/text_field/index.dart' show IosInputState, IosInputThemeData;
import '../components/form/text_selection/index.dart';
import '../components/navigation/navigation_bar/index.dart' show IosAppBarState;
import '../components/navigation/tab_bar/index.dart' show IosBottomTabBarState;
import '../components/navigation/tabs/index.dart' show IosTabsState;
import '../components/skin/index.dart' show ControlSkin;
import 'theme.dart' show IosColors;

export 'app.dart' show IosApp, IosScrollBehavior;
export 'theme.dart' show IosColors, IosDynamicColor, IosTextThemeData, IosTheme, IosThemeData;

part 'ios18.dart';
part 'ios26.dart';

typedef _Palette = ({Color primary, Color darkPrimary, double buttonRadius});

/// iOS 组件的设计版本，和运行设备的系统版本无关。
enum IosVersion {
  /// 经典圆角与按压淡化。
  ios18,

  /// 胶囊轮廓与玻璃质感。
  ios26,
}

/// 在 main 中通过 [Components.instance] 安装的 iOS 预设。
class IosComponents extends Components {
  @override
  IosButtonState createButtonState() => .new();

  @override
  IosButtonGroupState<D> createButtonGroupState<D>() => .new();

  @override
  IosIconButtonState createIconButtonState() => .new();

  @override
  IosFormState createFormState() => .new();

  @override
  IosFormItemState createFormItemState() => .new();

  @override
  IosSwitchState createSwitchState() => .new();

  @override
  IosCheckboxState<T> createCheckboxState<T>() => .new();

  @override
  IosRadioState<T> createRadioState<T>() => .new();

  @override
  IosInputState createInputState() => .new();

  @override
  IosFloatingToolbarState createFloatingToolbarState() => .new();

  @override
  IosProgressState createProgressState() => .new();

  @override
  IosContextMenuState createContextMenuState() => .new();

  @override
  IosPopupMenuState createPopupMenuState() => .new();

  @override
  IosMenuState createMenuState() => .new();

  @override
  IosTooltipState createTooltipState() => .new();

  @override
  IosAppBarState createAppBarState() => .new();

  @override
  IosBottomTabBarState createBottomTabBarState() => .new();

  @override
  IosTabsState<T> createTabsState<T>() => .new();

  @override
  IosListTileState createListTileState() => .new();

  @override
  IosDividerState createDividerState() => .new();

  @override
  IosBadgeState createBadgeState() => .new();

  @override
  IosTimePickerState createTimePickerState() => .new();

  @override
  IosDatePickerState createDatePickerState() => .new();

  @override
  IosPickerState<T> createPickerState<T extends Object>() => .new();

  @override
  IosSliderState<D> createSliderState<D>() => .new();

  /// 默认采用 iOS 18 外观。
  const IosComponents({this.version = .ios18, this.selectionStyle = const IosSelectionStyle()});

  /// 应用统一使用的设计版本。
  final IosVersion version;

  /// 文本输入与可选正文共用的选区反馈，默认在所有设备上采用 iOS 手柄与工具栏。
  @override
  final SelectionStyle selectionStyle;

  /// 检查 main 中选择的设计语言，不默默切换版本。
  static IosComponents of(BuildContext context) {
    final components = Components.instance;
    if (components is IosComponents) return components;
    throw FlutterError('请在 main 中将 Components.instance 设为 IosComponents。');
  }

  static const _choice = Style(
    minWidth: 44,
    minHeight: 44,
    padding: .symmetric(horizontal: 10, vertical: 6),
    cursor: SystemMouseCursors.click,
    userSelect: .none,
    fontSize: 17,
    borderRadius: .all(.circular(12)),
    onTap: .new(opacity: .65),
    onDisabled: .new(opacity: .38, cursor: SystemMouseCursors.basic),
  );

  @override
  Style get style {
    final palette = switch (version) {
      .ios18 => _ios18,
      .ios26 => _ios26,
    };
    return .new(
      vars: {
        IosVersion: version,
        ThemeType.primary: palette.primary,
        ThemeType.secondary: IosColors.systemGrey.color,
        ThemeType.success: IosColors.systemGreen.color,
        ThemeType.info: IosColors.systemBlue.color,
        ThemeType.warning: IosColors.systemOrange.color,
        ThemeType.error: IosColors.systemRed.color,
        Tokens.bgColor: IosColors.systemBackground.color,
        Tokens.cardColor: IosColors.secondarySystemBackground.color,
        Tokens.dividerColor: IosColors.separator.color,
        Tokens.text: Style(color: IosColors.label.color, iconColor: IosColors.label.color),

        Tokens.h1: const Style(fontSize: 34, fontWeight: .w700),
        Tokens.h2: const Style(fontSize: 28, fontWeight: .w700),
        Tokens.h3: const Style(fontSize: 22, fontWeight: .w600),
        Tokens.h4: const Style(fontSize: 20, fontWeight: .w600),
        Tokens.h5: const Style(fontSize: 17, fontWeight: .w600),
        Tokens.h6: const Style(fontSize: 15, fontWeight: .w600),
        Tokens.p: const Style(lineHeight: 1.4),
        Tokens.mark: const Style(textBackgroundColor: .new(0x66ffcc00)),
        Tokens.small: const Style(fontSize: 13),
        Tokens.code: const Style(fontFamily: 'Menlo', textBackgroundColor: .new(0x208e8e93)),
        Tokens.kbd: const Style(
          fontFamily: 'Menlo',
          fontSize: 13,
          padding: .symmetric(horizontal: 5, vertical: 1),
          bgColor: .new(0x208e8e93),
          border: .all(borderColor: .new(0x668e8e93)),
          borderRadius: .all(.circular(5)),
        ),
        Tokens.button: ButtonThemeData(
          minWidth: 44,
          minHeight: 44,
          blockMinHeight: 50,
          rounded: palette.buttonRadius,
          fontSize: 17,
          fontWeight: version == .ios26 ? .w500 : .w400,
          iconSize: 20,
          bgColor: transparent,
          borderWidth: 1,
          borderColor: palette.primary,
          padding: const .symmetric(horizontal: 16, vertical: 8),
        ),
        Tokens.iconButton: const IconButtonThemeData(size: 44, iconSize: 22, rounded: 22),
        Tokens.tabs: const Style(minWidth: 68),
        Tokens.input: const IosInputThemeData(),
        Tokens.picker: const IosPickerThemeData(),
        Tokens.slider: SliderThemeData(
          height: 44,
          trackHeight: ControlSkin.forVersion(version).trackThickness,
          thumbSize: version == .ios26 ? const .new(38, 24) : const .square(28),
        ),
        Tokens.checkbox: _choice,
        Tokens.radio: RadioThemeData(
          size: 23,
          style: _choice.copyWith(alignment: Alignment.center, widthFactor: 1, heightFactor: 1),
          spacing: 8,
        ),
        Tokens.switchControl: SwitchThemeData(
          style: const .new(
            minHeight: 44,
            widthFactor: 1,
            heightFactor: 1,
            alignment: .center,
            cursor: SystemMouseCursors.click,
            onDisabled: .new(opacity: .42, cursor: SystemMouseCursors.basic),
          ),
          trackStyle: .new(
            width: version == .ios26 ? 64 : 51,
            height: version == .ios26 ? 28 : 31,
            padding: const .all(2),
            borderRadius: .circular(999),
            clipBehavior: .none,
            bgColor: const .new(0xffe9e9ea),
            onSelected: const .new(bgColor: .new(0xff34c759)),
          ),
          thumbStyle: version == .ios26 ? const .new(width: 38, height: 24) : const .new(width: 27, height: 27),
        ),
      },
      onDark: .new(
        vars: {
          ThemeType.primary: palette.darkPrimary,
          ThemeType.secondary: IosColors.systemGrey.darkColor,
          ThemeType.success: IosColors.systemGreen.darkColor,
          ThemeType.info: IosColors.systemBlue.darkColor,
          ThemeType.warning: IosColors.systemOrange.darkColor,
          ThemeType.error: IosColors.systemRed.darkColor,
          Tokens.button: ButtonThemeData(borderColor: palette.darkPrimary),
          Tokens.bgColor: IosColors.systemBackground.darkColor,
          Tokens.cardColor: IosColors.secondarySystemBackground.darkColor,
          Tokens.dividerColor: IosColors.separator.darkColor,
          Tokens.text: Style(color: IosColors.label.darkColor, iconColor: IosColors.label.darkColor),
          Tokens.switchControl: const SwitchThemeData(
            trackStyle: .new(
              bgColor: .new(0xff39393d),
              onSelected: .new(bgColor: .new(0xff30d158)),
            ),
          ),
        },
      ),
    );
  }
}
