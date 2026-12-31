import 'package:flutter/rendering.dart' show RenderObject, RenderView;

import '../../../flutter_widgets.dart';
import '../../styles/selection/index.dart';
import '../../styles/style/style.dart' show Style;
import '../div/index.dart' show Div;
import '../icon/icons.dart' show PlatformIcons;
import '../scroll/index.dart';
import 'token.dart' show TokenExt, Tokens;



/// 内核提供的根样式、平台图标、选区和滚动预设。无需安装上层组件库即可使用。
///
/// 继承后覆写 [selectionStyle]、[scrollbarBuilder] 或 [refresherBuilder]，分别定制选区、滚动条和刷新器。
/// 实例不持有会话、滚动位置或动画状态，可在整个子树复用。
@immutable
class Components {
  const Components();

  static Components instance = Components();

  /// 根样式。覆写时可用 `super.style.merge(...)` 保留默认变量和暗色覆盖。
  Style get style => const .new(
    vars: TokenExt.lightColors,
    onDark: .new(vars: TokenExt.darkColors),
  );

  /// 默认跟随目标平台。覆写可为子树指定图标集。
  PlatformIcons get icons => .current;

  /// 当前子树的选区样式。各项均以这份样式为准，不回退到外层。
  SelectionStyle get selectionStyle => const .new();

  /// 当前子树的默认滚动物理。局部指定 physics 优先，平台取自当前滚动区的 ScrollBehavior。
  ScrollPhysics scrollPhysics(TargetPlatform platform) => switch (platform) {
    .android || .fuchsia => .clamp,
    .macOS => const BounceScrollPhysics(fast: true),
    _ => .bounce,
  };

  /// 硬边界的画面效果。默认直接使用 Flutter 的拉伸组件，返回 null 不安装效果。
  Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  get overscrollBuilder => StretchEffect.new;

  /// 列表未指定滚动条时，按当前滚动行为的平台选择默认滚动条。返回 [NoScrollbar] 可关闭。
  ScrollbarBuilder get scrollbarBuilder => (context) {
    // Scroll 在本层作用域内构建预设；双轴和编辑器用自身 context，不能继承外层单轴的覆盖。
    final host = context.widget is Builder ? Scroll.maybeOf(context) : null;
    final behavior = host?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidScrollbar(),
      .iOS => const IosScrollbar(),
      _ => const DesktopScrollbar(),
    };
  };

  /// 按平台选择可共享的刷新配置。主动操作使用本层 [ScrollState.showRefresh] 和 [ScrollState.closeRefresh]。
  RefresherBuilder get refresherBuilder => (context) {
    final host = context.widget is Builder ? Scroll.maybeOf(context) : null;
    final behavior = host?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  };
}
