import '../../../flutter_widgets.dart';

/// 在滚动宿主的环境中选择滚动条实现。
typedef ScrollbarBuilder = Scrollbar Function(BuildContext context);

/// 可复用的滚动条策略。位置和控制器由宿主持有，每个方向单独构建。
@immutable
abstract class Scrollbar {
  const Scrollbar();

  /// 使用 [details] 的方向和控制器装饰 [child]，不要另建滚动位置。
  Widget build(BuildContext context, Widget child, ScrollableDetails details);
}

/// 在已注入滚动条的子树内关闭单个容器的滚动条。
class NoScrollbar extends Scrollbar {
  const NoScrollbar();

  @override
  Widget build(BuildContext context, Widget child, ScrollableDetails details) => child;
}
