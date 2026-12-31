import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show SelectionStyle, Style;

import '../basic/button/button.dart' show ButtonState;
import '../basic/icon_button/icon_button.dart' show IconButtonState;
import 'theme.dart' show ThemeType, Tokens;

/// 应用的组件实现和默认样式。未指定品牌时使用基础实现。
///
/// 在 main 中设置 [instance]，覆写 [createButtonState] 选择按钮实现。
/// 各挂载点独立管理状态，不在这里保存焦点、动画或滚动位置。
@immutable
class Components {
  const Components();

  /// 在 main 中选择应用实现。赋值不会重建已挂载的组件。
  static Components instance = const .new();

  /// 每次挂载创建一个新按钮状态。品牌子类覆盖此方法，不转发配置。
  ButtonState createButtonState() => .new();

  /// 根样式。覆写时可用 `super.style.merge(...)` 保留默认变量和暗色覆盖。
  Style get style => const .new(
    vars: {
      ThemeType.primary: Color(0xff409eff),
      ThemeType.secondary: Color(0xff409eff),
      ThemeType.success: Color(0xff67c23a),
      ThemeType.info: Color(0xff909399),
      ThemeType.warning: Color(0xffe6a23c),
      ThemeType.error: Color(0xfff56c6c),
      Tokens.white: Color(0xffffffff),
      Tokens.black: Color(0xff000000),
      Tokens.bgColor: Color(0xffeeeeee),
      Tokens.cardColor: Color(0xffffffff),
      Tokens.textColor: Color(0xff242424),
      Tokens.iconColor: Color(0xff242424),
      Tokens.dividerColor: Color(0x18000000),
    },
    onDark: .new(
      vars: {
        Tokens.bgColor: Color(0xff303438),
        Tokens.cardColor: Color(0xff3a3e42),
        Tokens.textColor: Color(0xfff1f2f3),
        Tokens.iconColor: Color(0xfff1f2f3),
        Tokens.dividerColor: Color(0x24ffffff),
      },
    ),
  );

  /// 默认跟随目标平台。覆写可为应用指定图标集。
  PlatformIcons get icons => .current;

  /// 每次挂载创建独立的图标按钮状态。
  IconButtonState createIconButtonState() => .new();

  /// 应用默认的选区样式。
  SelectionStyle get selectionStyle => const .new();

  /// 应用默认的滚动物理。局部指定 physics 优先，平台取自当前滚动区的 ScrollBehavior。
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
