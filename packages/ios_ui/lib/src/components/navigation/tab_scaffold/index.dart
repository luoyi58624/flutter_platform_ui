import 'package:core_widgets/base_widgets.dart' show BottomTabBarItem;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../../presentation/page_route/index.dart';
import '../../layout/page_scaffold/index.dart';
import '../tab_bar/index.dart';

/// 外部控制标签栏。控制器由创建方释放，可在不进入标签页的情况下切换标签。
class CupertinoTabController extends ValueNotifier<int> {
  /// 初始下标从 0 开始。
  CupertinoTabController({int initialIndex = 0}) : assert(initialIndex >= 0), super(initialIndex);

  /// 当前页下标，设置相同值不会重复通知。
  int get index => value;
  set index(int next) {
    if (next < 0) throw RangeError.value(next, 'index');
    value = next;
  }
}

/// 按需创建并保留每个标签的子树。隐藏的页面不会响应焦点、动画或系统返回。
class CupertinoTabScaffold extends StatefulWidget {
  /// [tabBuilder] 可返回普通页面，或为每个标签提供独立的 [CupertinoTabView]。
  const CupertinoTabScaffold({
    super.key,
    required this.items,
    required this.tabBuilder,
    this.controller,
    this.initialIndex = 0,
    this.onTap,
    this.onReselect,
    this.activeColor,
    this.inactiveColor,
    this.backgroundColor,
    this.tabBarStyle,
    this.followFinger = true,
    this.resizeToAvoidBottomInset = true,
    this.extendBody = false,
  }) : assert(initialIndex >= 0);

  /// 标签定义，与 CupertinoTabBar 共用。
  final List<BottomTabBarItem> items;

  /// 按下标构建页面，不会提前创建未访问的页面。
  final IndexedWidgetBuilder tabBuilder;

  /// 可选的外部控制器。提供时优先于 [initialIndex]。
  final CupertinoTabController? controller;

  /// 无控制器时的初始页。
  final int initialIndex;

  /// 用户操作回调，包括再点同一标签。
  final ValueChanged<int>? onTap;

  /// 再点当前标签时额外通知，可用于回到该标签的根路由。
  final ValueChanged<int>? onReselect;

  /// 选中、未选中图标和整页底色。
  final Color? activeColor, inactiveColor, backgroundColor;

  /// 底栏的额外样式。
  final Style? tabBarStyle;

  /// 是否避让键盘或让正文延伸至底栏背后。
  final bool resizeToAvoidBottomInset, extendBody;

  /// 传给 [CupertinoTabBar.followFinger]，控制底栏能否在栏外继续滑选。
  final bool followFinger;

  @override
  State<CupertinoTabScaffold> createState() => _TabScaffoldState();
}

class _TabScaffoldState extends State<CupertinoTabScaffold> {
  late int _index;
  final Set<int> _visited = {};

  /// 动态删除标签或禁用当前项时，寻找仍可用的页面。
  int _validIndex(int index) {
    if (index >= 0 && index < widget.items.length && widget.items[index].enabled) return index;
    final first = widget.items.indexWhere((item) => item.enabled);
    if (first < 0) throw FlutterError('CupertinoTabScaffold 至少需要一个可用的标签。');
    final controller = widget.controller;
    if (controller != null) {
      // 不能在父级 build 期间通知控制器的其他订阅者，也不能覆盖同一帧内的新选择。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.controller == controller && controller.index == index) controller.index = _index;
      });
    }
    return first;
  }

  @override
  void initState() {
    super.initState();
    _index = _validIndex(widget.controller?.index ?? widget.initialIndex);
    widget.controller?.addListener(_sync);
  }

  @override
  void didUpdateWidget(CupertinoTabScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_sync);
      widget.controller?.addListener(_sync);
    }
    _visited.removeWhere((i) => i >= widget.items.length);
    _index = _validIndex(widget.controller?.index ?? _index);
  }

  void _sync() {
    final index = _validIndex(widget.controller!.index);
    if (_index != index) setState(() => _index = index);
  }

  void _select(int index) {
    final reselect = index == _index;
    if (widget.controller != null) {
      widget.controller!.index = index;
    } else if (!reselect) {
      setState(() => _index = index);
    }
    widget.onTap?.call(index);
    if (reselect) widget.onReselect?.call(index);
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_sync);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.items.length >= 2, 'CupertinoTabScaffold 至少需要两个标签。');
    _visited.add(_index);
    return CupertinoPageScaffold(
      safeArea: false,
      backgroundColor: widget.backgroundColor,
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      extendBody: widget.extendBody,
      bottomBar: CupertinoTabBar(
        currentIndex: _index,
        followFinger: widget.followFinger,
        items: widget.items,
        activeColor: widget.activeColor,
        inactiveColor: widget.inactiveColor,
        style: widget.tabBarStyle,
        onTap: _select,
      ),
      child: IndexedStack(
        index: _index,
        sizing: .expand,
        children: [
          for (var i = 0; i < widget.items.length; i++)
            if (!_visited.contains(i))
              const SizedBox.shrink()
            else
              ExcludeFocus(
                excluding: _index != i,
                child: TickerMode(
                  enabled: _index == i,
                  child: Builder(builder: (context) => widget.tabBuilder(context, i)),
                ),
              ),
        ],
      ),
    );
  }
}

/// 标签内部的独立导航器。仅可见的标签响应系统返回，详情页退出后底栏仍然可用。
class CupertinoTabView extends StatefulWidget {
  /// 每个标签应使用不同的导航器 key 和观察者。可用 Navigator.of(context) 在本标签内跳转。
  const CupertinoTabView({
    super.key,
    required this.builder,
    this.navigatorKey,
    this.defaultTitle,
    this.routes = const {},
    this.onGenerateRoute,
    this.onUnknownRoute,
    this.navigatorObservers = const [],
    this.restorationScopeId,
  });

  /// 标签根页面。
  final WidgetBuilder builder;

  /// 外部导航器 key，可配合 onReselect 回到标签首页。
  final GlobalKey<NavigatorState>? navigatorKey;

  /// 标签根页面的导航标题。
  final String? defaultTitle;

  /// 本标签的命名路由。
  final Map<String, WidgetBuilder> routes;

  /// 命名路由未匹配时的路由工厂。
  final RouteFactory? onGenerateRoute, onUnknownRoute;

  /// 仅观察本标签的路由。
  final List<NavigatorObserver> navigatorObservers;

  /// 标签内的状态恢复作用域。
  final String? restorationScopeId;

  @override
  State<CupertinoTabView> createState() => _TabViewState();
}

class _TabViewState extends State<CupertinoTabView> {
  final _localKey = GlobalKey<NavigatorState>();
  GlobalKey<NavigatorState> get _key => widget.navigatorKey ?? _localKey;

  Route<dynamic>? _route(RouteSettings settings) {
    final root = settings.name == Navigator.defaultRouteName;
    final builder = root ? widget.builder : widget.routes[settings.name];
    if (builder == null) return widget.onGenerateRoute?.call(settings);
    return CupertinoPageRoute<dynamic>(
      settings: settings,
      title: root ? widget.defaultTitle : null,
      builder: root
          ? (context) => context.dependOnInheritedWidgetOfExactType<_RootBuilder>()!.builder(context)
          : builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = TickerMode.valuesOf(context).enabled;
    return NavigatorPopHandler<Object?>(
      enabled: active,
      onPopWithResult: (result) {
        // 同一外层 PopScope 会通知所有兄弟节点，隐藏标签必须显式忽略。
        if (active) _key.currentState?.maybePop(result);
      },
      child: _RootBuilder(
        builder: widget.builder,
        child: Navigator(
          key: _key,
          onGenerateRoute: _route,
          onUnknownRoute: widget.onUnknownRoute,
          observers: widget.navigatorObservers,
          restorationScopeId: widget.restorationScopeId,
        ),
      ),
    );
  }
}

/// Navigator 缓存了首页路由，外层替换构建器时仍要让原页面读到新参数。
class _RootBuilder extends InheritedWidget {
  const _RootBuilder({required this.builder, required super.child});
  final WidgetBuilder builder;

  @override
  bool updateShouldNotify(_RootBuilder oldWidget) => builder != oldWidget.builder;
}
