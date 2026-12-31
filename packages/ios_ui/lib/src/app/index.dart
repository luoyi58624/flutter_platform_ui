import 'package:core_widgets/base_widgets.dart' show ButtonThemeData;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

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

/// 通过 [ComponentProvider] 安装的 iOS 预设。切换 [version] 时保留组件状态。
class CupertinoComponents extends Components {
  /// 默认采用 iOS 18 外观。
  const CupertinoComponents({this.version = .ios18, this.selectionStyle = const CupertinoSelectionStyle()});

  /// 当前子树统一使用的设计版本。
  final CupertinoVersion version;

  /// 文本输入与可选正文共用的选区反馈，默认在所有设备上采用 iOS 手柄与工具栏。
  @override
  final SelectionStyle selectionStyle;

  /// 订阅最近的预设，避免在未安装或混用其他品牌时默默套用另一套外观。
  static CupertinoComponents of(BuildContext context) {
    final components = ComponentProvider.maybeOf(context);
    if (components is CupertinoComponents) return components;
    throw FlutterError('请在应用入口通过 ComponentProvider 安装 CupertinoComponents。');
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
          Tokens.bgColor: const Color(0xffffffff),
          Tokens.cardColor: const Color(0xfff2f2f7),
          Tokens.textColor: const Color(0xff000000),
          Tokens.iconColor: const Color(0xff000000),
          ThemeType.primary: palette.primary,
          Tokens.button: ButtonThemeData(
            height: 44,
            blockHeight: 50,
            rounded: palette.buttonRadius,
            fontSize: 17,
            iconSize: 20,
            // 按钮主题逐字段合并，不能沿用外层品牌的底色和描边。
            bgColor: const .new(0x00000000),
            borderWidth: 0,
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
