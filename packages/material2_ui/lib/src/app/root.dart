import 'package:core_widgets/core_widgets.dart';

import '../theme/token.dart';

/// 提供根样式和基础颜色。仅使用 Div 的样式继承，不负责安装选区或分派组件。
class Material2Root extends StatelessWidget {
  const Material2Root({super.key, this.style, this.theme, required this.child});

  /// 局部覆盖默认值，暗色和选区样式按照 Style.merge 合并。
  final Style? style;

  /// 应用级基础样式，优先级低于本次 style。
  final Style? theme;
  final Widget child;

  static const _base = Style(
    vars: TokenExt.lightColors,
    onDark: Style(vars: TokenExt.darkColors),
  );

  static Style _colors(Style source) {
    final vars = source.vars;
    final dark = source.onDark;
    return source.copyWith(
      color: source.color ?? vars?[Tokens.textColor],
      iconColor: source.iconColor ?? vars?[Tokens.iconColor],
      bgColor: source.bgColor ?? vars?[Tokens.bgColor],
      onDark: dark == null ? null : _colors(dark),
    );
  }

  @override
  Widget build(BuildContext context) => Div(style: _colors(_base.merge(theme).merge(style)), child: child);
}
