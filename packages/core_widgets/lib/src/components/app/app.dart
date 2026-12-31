import 'package:flutter/rendering.dart' show RenderObject, RenderView;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import 'components.dart';
import 'theme.dart' show Tokens;

/// 在视图根部合并 [Components.instance] 的样式，不向子树注入组件实现。
///
/// 放在 WidgetsApp 和路由之外。局部调整样式请使用 [Div]。
final class App extends StatelessWidget {
  const App({super.key, this.style, required this.child});

  /// 覆盖全局预设。变量按键合并，暗色和选区样式按字段合并。
  final Style? style;

  /// 应用根组件，通常是 WidgetsApp 或包含它的组件。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 允许无布局的启动包装，但不能在已有布局、页面或另一个 App 中重新安装根样式。
    if (context.findAncestorRenderObjectOfType<RenderObject>() is! RenderView) {
      throw FlutterError('App 只能放在视图根部，不能局部插入。局部样式请使用 Div。');
    }
    return Div(style: _rootStyle(Components.instance.style.merge(style)), child: child);
  }

  /// 亮暗两层分别将文本和图标预设应用到根 Div，同层显式样式优先。
  static Style _rootStyle(Style source) {
    final vars = source.vars;
    final dark = source.onDark;
    if (vars == null && dark == null) return source;
    final text = vars?[Tokens.text] as Style?;
    final root = source.copyWith(
      bgColor: source.bgColor ?? vars?[Tokens.bgColor],
      onDark: dark == null ? null : _rootStyle(dark),
    );
    return text?.merge(root) ?? root;
  }
}
