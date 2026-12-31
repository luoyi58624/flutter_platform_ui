import 'package:core_widgets/base_widgets.dart' show Components, ThemeType, Tokens;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components/basic/button/index.dart' show CupertinoButtonState;
import '../components/form/text_selection/index.dart';

export 'app.dart' show CupertinoApp, CupertinoScrollBehavior;
export 'theme.dart'
    show CupertinoColors, CupertinoDynamicColor, CupertinoTextThemeData, CupertinoTheme, CupertinoThemeData;

part 'ios18.dart';
part 'ios26.dart';

typedef _Palette = ({Color primary, Color darkPrimary, double buttonRadius});

/// iOS 组件的设计版本，和运行设备的系统版本无关。
enum CupertinoVersion {
  /// 经典圆角与按压淡化。
  ios18,

  /// 胶囊轮廓与玻璃质感。
  ios26,
}

/// 在 main 中通过 [Components.instance] 安装的 iOS 预设。
class CupertinoComponents extends Components {
  @override
  CupertinoButtonState createButtonState() => .new();

  /// 默认采用 iOS 18 外观。
  const CupertinoComponents({this.version = .ios18, this.selectionStyle = const CupertinoSelectionStyle()});

  /// 应用统一使用的设计版本。
  final CupertinoVersion version;

  /// 文本输入与可选正文共用的选区反馈，默认在所有设备上采用 iOS 手柄与工具栏。
  @override
  final SelectionStyle selectionStyle;

  /// 检查 main 中选择的设计语言，不默默切换版本。
  static CupertinoComponents of(BuildContext context) {
    final components = Components.instance;
    if (components is CupertinoComponents) return components;
    throw FlutterError('请在 main 中将 Components.instance 设为 CupertinoComponents。');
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
          CupertinoVersion: version,
          Tokens.bgColor: const Color(0xffffffff),
          Tokens.cardColor: const Color(0xfff2f2f7),
          Tokens.textColor: const Color(0xff000000),
          Tokens.iconColor: const Color(0xff000000),
          ThemeType.primary: palette.primary,
          Tokens.buttonBlockHeight: 50,
          Tokens.button: Style(
            minHeight: 44,
            borderRadius: .all(.circular(palette.buttonRadius)),
            fontSize: 17,
            iconSize: 20,
            bgColor: const .new(0x00000000),
          ),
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
