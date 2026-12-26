import 'package:core_widgets/flutter_widgets.dart';

/// 后退直接使用 Navigator 的页面栈，只为已退出的命名页面保留前进记录。
class RouteHistory extends NavigatorObserver with ChangeNotifier {
  final _forward = <RouteSettings>[];
  bool _replaying = false;
  String? _currentName;

  /// 首页不能后退，避免快捷键把根路由弹出。
  bool get canGoBack => navigator?.canPop() ?? false;

  /// 至少有一个通过返回操作退出的页面可以重新打开。
  bool get canGoForward => _forward.isNotEmpty;

  /// 打开新页面；当前已在目标页时不重复压栈。
  void open(String name) {
    if (_currentName != name) navigator?.pushNamed<void>(name);
  }

  /// 与标题栏返回使用同一个 Navigator，实际出栈后由 [didPop] 记录历史。
  void goBack() {
    if (canGoBack) navigator!.pop();
  }

  /// 按退出的逆序重建页面，保留更远的前进记录。
  void goForward() {
    final nav = navigator;
    if (nav == null || !canGoForward) return;
    final next = _forward.last;
    _replaying = true;
    try {
      // didPush 在压栈时同步触发，返回的 Future 要到页面退出后才完成。
      nav.pushNamed<void>(next.name!, arguments: next.arguments);
    } finally {
      _replaying = false;
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    if (_replaying) {
      _forward.removeLast();
    } else {
      _forward.clear();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && route.settings.name != null) _forward.add(route.settings);
  }

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _currentName = topRoute.settings.name;
    notifyListeners();
  }
}
