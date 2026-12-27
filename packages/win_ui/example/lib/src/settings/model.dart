import 'package:flutter/foundation.dart';

import '../desktop/session.dart';
import 'catalog.dart';

/// 空查询和空页面是主页；非空查询和空页面是完整搜索结果。
typedef SettingsLocation = ({SettingPage? page, String query});

/// 设置窗口的浏览记录独立于桌面会话。通过快捷方式打开的页面同样可以返回主页。
class SettingsModel extends ChangeNotifier {
  SettingsModel(this.instance) {
    _route();
    instance.route.addListener(_route);
  }

  final AppInstance instance;
  static const SettingsLocation home = (page: null, query: '');
  final List<SettingsLocation> _visits = [home];
  int _current = 0;
  SettingsLocation get location => _visits[_current];
  SettingPage? get page => location.page;
  bool get canGoBack => _current > 0;
  bool get canGoForward => _current + 1 < _visits.length;

  /// 消费导航请求；下一次从桌面右键进入同一个地址也应生效。
  void _route() {
    final value = instance.route.value;
    if (value == null) return;
    instance.route.value = null;
    if (value.isEmpty || value == 'home') {
      goHome();
    } else if (SettingPage.byId(value) case final target?) {
      open(target);
    } else {
      search(value);
    }
  }

  void _visit(SettingsLocation next) {
    if (location == next) return;
    _visits.removeRange(_current + 1, _visits.length);
    _visits.add(next);
    _current++;
    notifyListeners();
  }

  void goHome() => _visit(home);
  void open(SettingPage target) => _visit((page: target, query: ''));
  void search(String query) {
    final text = query.trim();
    if (text.isNotEmpty) _visit((page: null, query: text));
  }

  void back() {
    if (!canGoBack) return;
    _current--;
    notifyListeners();
  }

  void forward() {
    if (!canGoForward) return;
    _current++;
    notifyListeners();
  }

  @override
  void dispose() {
    instance.route.removeListener(_route);
    super.dispose();
  }
}
