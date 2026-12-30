import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components/form/text_selection/index.dart';
import 'index.dart' show CupertinoComponents, CupertinoVersion;

/// 随明暗模式和高对比度变化的语义颜色。调用 [resolveFrom] 时才订阅当前环境。
@immutable
class CupertinoDynamicColor {
  /// 高对比度配色可选；没有提供时沿用对应明暗模式下的常规颜色。
  const CupertinoDynamicColor({
    required this.color,
    required this.darkColor,
    this.highContrastColor,
    this.darkHighContrastColor,
  });

  /// 浅色与深色环境的颜色。
  final Color color, darkColor;

  /// 提高对比度时的浅色与深色变体。
  final Color? highContrastColor, darkHighContrastColor;

  /// 从组件作用域读取明暗模式，兼容局部主题和弹层。
  Color resolveFrom(BuildContext context) {
    final dark = ThemeModeProvider.isDark(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    if (dark) return contrast ? darkHighContrastColor ?? darkColor : darkColor;
    return contrast ? highContrastColor ?? color : color;
  }
}

/// 常用语义色。业务强调色应优先读取应用主题中的 primary。
abstract final class CupertinoColors {
  /// 正文。
  static const label = CupertinoDynamicColor(color: .new(0xff000000), darkColor: .new(0xffffffff));

  /// 附加说明。
  static const secondaryLabel = CupertinoDynamicColor(
    color: .new(0x993c3c43),
    darkColor: .new(0x99ebebf5),
    highContrastColor: .new(0xcc3c3c43),
    darkHighContrastColor: .new(0xccebebf5),
  );

  /// 列表和工具栏的细分隔线。
  static const separator = CupertinoDynamicColor(
    color: .new(0x4a3c3c43),
    darkColor: .new(0x99545458),
    highContrastColor: .new(0x993c3c43),
    darkHighContrastColor: .new(0xff85858a),
  );

  /// 普通页面背景。
  static const systemBackground = CupertinoDynamicColor(color: .new(0xffffffff), darkColor: .new(0xff000000));

  /// 分组背景。
  static const secondarySystemBackground = CupertinoDynamicColor(color: .new(0xfff2f2f7), darkColor: .new(0xff1c1c1e));

  /// 默认链接与选择色。
  static const systemBlue = CupertinoDynamicColor(
    color: .new(0xff007aff),
    darkColor: .new(0xff0a84ff),
    highContrastColor: .new(0xff0040dd),
    darkHighContrastColor: .new(0xff409cff),
  );

  /// 删除、错误等警示。
  static const systemRed = CupertinoDynamicColor(
    color: .new(0xffff3b30),
    darkColor: .new(0xffff453a),
    highContrastColor: .new(0xffd70015),
    darkHighContrastColor: .new(0xffff6961),
  );

  /// 表示成功或开启。
  static const systemGreen = CupertinoDynamicColor(color: .new(0xff34c759), darkColor: .new(0xff30d158));

  /// 橙色提醒。
  static const systemOrange = CupertinoDynamicColor(color: .new(0xffff9500), darkColor: .new(0xffff9f0a));

  /// 次要图标和占位信息。
  static const systemGrey = CupertinoDynamicColor(color: .new(0xff8e8e93), darkColor: .new(0xff98989d));
}

/// 组件排版，按字段叠加在当前版本的默认样式上。
@immutable
class CupertinoTextThemeData {
  /// 各类文字只需填写要覆盖的样式。
  const CupertinoTextThemeData({
    this.textStyle,
    this.navTitleTextStyle,
    this.navLargeTitleTextStyle,
    this.actionTextStyle,
  });

  /// 页面正文。
  final Style? textStyle;

  /// 导航栏居中标题和大标题。
  final Style? navTitleTextStyle, navLargeTitleTextStyle;

  /// 按钮的文字样式。
  final Style? actionTextStyle;
}

/// 可共享的应用主题。未指定的明暗模式跟随外部主题或平台。
@immutable
class CupertinoThemeData {
  /// 颜色同时作用于浅色和深色。按模式分别设置时可用 [style] 的 onDark。
  const CupertinoThemeData({
    this.brightness,
    this.primaryColor,
    this.scaffoldBackgroundColor,
    this.barBackgroundColor,
    this.textTheme = const .new(),
    this.selectionStyle,
    this.style,
  });

  /// 强制指定明暗模式。
  final Brightness? brightness;

  /// 覆盖强调色、页面底色与栏背景色。
  final Color? primaryColor, scaffoldBackgroundColor, barBackgroundColor;

  /// 组件字体与排版。
  final CupertinoTextThemeData textTheme;

  /// 自定义选区菜单或放大镜。未指定时沿用外层 iOS 选区预设。
  final SelectionStyle? selectionStyle;

  /// 额外的 core_widgets 样式与变量。
  final Style? style;

  /// 同时覆盖两层变量，防止在暗色模式下被预设的 onDark 重新覆盖。
  Style get _root {
    final colors = Style(vars: {ThemeType.primary: ?primaryColor, Tokens.bgColor: ?scaffoldBackgroundColor});
    return colors.copyWith(onDark: colors).merge(textTheme.textStyle).merge(style);
  }
}

/// 在任意子树安装一套 iOS 组件预设，切换版本不替换导航器和表单状态。
class CupertinoTheme extends StatelessWidget {
  /// 省略 [version] 时沿用上层 iOS 版本，没有上层时默认为 iOS 18。
  const CupertinoTheme({super.key, required this.data, required this.child, this.version});

  /// 局部主题和组件版本。
  final CupertinoThemeData data;
  final CupertinoVersion? version;

  /// 使用该主题的子树。
  final Widget child;

  /// 读取局部主题。只安装了 [CupertinoComponents] 时仍能使用默认配置。
  static CupertinoThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ThemeScope>()?.data ?? const .new();

  @override
  Widget build(BuildContext context) {
    final inherited = ComponentProvider.maybeOf(context);
    final parent = inherited is CupertinoComponents ? inherited : null;
    return ThemeModeProvider(
      data: .new(brightness: data.brightness),
      child: ComponentProvider(
        components: CupertinoComponents(
          version: version ?? parent?.version ?? .ios18,
          selectionStyle: data.selectionStyle ?? parent?.selectionStyle ?? const CupertinoSelectionStyle(),
        ),
        style: data._root,
        child: _ThemeScope(data: data, child: child),
      ),
    );
  }
}

class _ThemeScope extends InheritedTheme {
  const _ThemeScope({required this.data, required super.child});
  final CupertinoThemeData data;

  @override
  bool updateShouldNotify(_ThemeScope oldWidget) => data != oldWidget.data;

  @override
  Widget wrap(BuildContext context, Widget child) => _ThemeScope(data: data, child: child);
}
