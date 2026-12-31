import 'package:core_widgets/base_widgets.dart' show ButtonThemeData, Components, ThemeType, Tokens;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components/basic/button/index.dart' show IosButtonState;
import '../components/basic/icon_button/index.dart' show IosIconButtonState;
import '../components/form/text_selection/index.dart';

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
  IosIconButtonState createIconButtonState() => .new();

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

  @override
  Style get style {
    final palette = switch (version) {
      .ios18 => _ios18,
      .ios26 => _ios26,
    };
    return super.style.merge(
      Style(
        vars: {
          IosVersion: version,
          Tokens.bgColor: const Color(0xffffffff),
          Tokens.cardColor: const Color(0xfff2f2f7),
          Tokens.textColor: const Color(0xff000000),
          Tokens.iconColor: const Color(0xff000000),
          ThemeType.primary: palette.primary,

          Tokens.button: ButtonThemeData(
            minWidth: 44,
            minHeight: 44,
            blockMinHeight: 50,
            rounded: palette.buttonRadius,
            fontSize: 17,
            fontWeight: version == .ios26 ? .w500 : .w400,
            iconSize: 20,
            bgColor: const .new(0x00000000),
            borderWidth: 0,
          ),
          Tokens.iconButton: const Style(width: 44, height: 44, iconSize: 22, borderRadius: .all(.circular(22))),
        },
        onDark: .new(
          vars: {
            Tokens.bgColor: const Color(0xff000000),
            Tokens.cardColor: const Color(0xff1c1c1e),
            Tokens.textColor: const Color(0xffffffff),
            Tokens.iconColor: const Color(0xffffffff),
            ThemeType.primary: palette.darkPrimary,
          },
        ),
      ),
    );
  }
}
