import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';

/// 提供根样式和组件预设。未指定时沿用祖先的预设，最外层默认使用 [M2Components]。
class Material2Root extends StatelessWidget {
  const Material2Root({super.key, this.style, this.theme, this.components, required this.child});

  /// 覆写整份组件预设。传入 const Components() 保留核心选区和滚动组件，不添加平台操作。
  final Components? components;

  /// 局部覆盖默认值，暗色和选区样式按照 Style.merge 合并。
  final Style? style;

  /// 应用级基础样式，优先级低于本次 style。
  final Style? theme;
  final Widget child;

  @override
  Widget build(BuildContext context) => ComponentProvider(
    components: components ?? ComponentProvider.maybeOf(context) ?? const M2Components(),
    style: theme?.merge(style) ?? style,
    child: child,
  );
}
