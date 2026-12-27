import 'package:flutter/foundation.dart';

import '../desktop/catalog.dart';
import '../desktop/session.dart';
import '../files/store.dart';
import '../settings/catalog.dart';

/// 每个标签页一条独立的导航栈，回退后访问新页面仅截断本标签的前进记录。
class BrowserTab {
  BrowserTab(this.id, String start) : _paths = [start];
  final int id;
  final List<String> _paths;
  int _cursor = 0;
  double zoom = 1;
  String get route => _paths[_cursor];
  bool get canBack => _cursor > 0;
  bool get canForward => _cursor + 1 < _paths.length;
  void _go(String path) {
    if (path == route) return;
    _paths.removeRange(_cursor + 1, _paths.length);
    _paths.add(path);
    if (_paths.length > 100) _paths.removeAt(0);
    _cursor = _paths.length - 1;
  }
}

/// 仅解释内置路由、示例文件和本地搜索词，不把输入交给平台浏览器、脚本或网络。
/// 文件 URI 保存稳定标识而非路径，改名、移动、回收和还原能实时反映在所有页签中。
class LocalBrowser extends ChangeNotifier {
  LocalBrowser(this.session, this.instance) {
    final page = instance.route.value;
    instance.route.value = null;
    _insert(page == null ? home : _resolve(page));
    instance.route.addListener(_receive);
    session.files.addListener(_fileChange);
  }
  static const home = 'edge://newtab';
  static const favorites = 'edge://favorites';
  static const history = 'edge://history';
  static const permissions = 'edge://permissions';
  final DesktopSession session;
  final AppInstance instance;
  final tabs = <BrowserTab>[];
  final _closed = <({int index, BrowserTab tab})>[];
  final _files = <String, Entry>{};
  late BrowserTab current;
  int _serial = 0;
  int revision = 0;
  String get route => current.route;
  String get title => '${label(route)} - Microsoft Edge';
  List<String> get saved => session.favoritePages;
  bool get bookmarked => saved.contains(route);
  bool get canReopen => _closed.isNotEmpty;
  FileStore get fs => session.files;
  String app(DeskApp app) => 'edge://guide/${app.name}';
  String settings(SettingPage page) => 'edge://settings/${page.name}';
  String file(Entry item) => 'edge://file/${item.id}';
  String search(String query) => 'edge://search?q=${Uri.encodeQueryComponent(query)}';

  SettingPage? setting(String path) =>
      path.startsWith('edge://settings/') ? SettingPage.byId(path.split('/').last) : null;
  DeskApp? guide(String path) =>
      path.startsWith('edge://guide/') ? DeskApp.values.where((a) => a.name == path.split('/').last).firstOrNull : null;
  String? query(String path) {
    if (!path.startsWith('edge://search?q=')) return null;
    try {
      return Uri.tryParse(path)?.queryParameters['q'];
    } on FormatException {
      return null;
    }
  }

  Entry? entry(String path) {
    if (!path.startsWith('edge://file/')) return null;
    final cached = _files[path];
    if (cached != null) return cached;
    final id = int.tryParse(path.split('/').last);
    if (id == null) return null;
    final item = fs.byId(id);
    return item == null ? null : _files[path] = item;
  }

  String label(String path) {
    if (path.startsWith('edge://file/')) return entry(path)?.name ?? '文件不可用';
    if (guide(path) case final target?) return '${target.title}帮助';
    if (setting(path) case final page?) return '设置 · ${page.title}';
    if (query(path) case final q?) return '$q - 搜索';
    return switch (path) {
      home => '新建标签页',
      favorites => '收藏夹',
      history => '历史记录',
      permissions => '站点权限',
      _ => '此地址不可用',
    };
  }

  String display(String path) => switch (path) {
    home => '',
    _ when path.startsWith('edge://file/') && entry(path) != null => entry(path)!.path,
    _ => query(path) ?? path,
  };

  String _resolve(String raw) {
    final word = raw.trim();
    if (word.isEmpty || word == 'about:blank') return home;
    if (word.startsWith('file:') && int.tryParse(word.substring(5)) != null) return 'edge://file/${word.substring(5)}';
    if (word.startsWith('help:')) {
      final target = SettingPage.byId(word.substring(5));
      if (target != null) return settings(target);
    }
    if (word == 'explorer') return app(.explorer);
    if (word.startsWith('app:')) {
      final target = DeskApp.values.where((a) => a.name == word.substring(4)).firstOrNull;
      if (target != null) return app(target);
    }
    if (word.startsWith('edge://')) return word.endsWith('/') ? word.substring(0, word.length - 1) : word;
    if (word.contains(r'\') || word.startsWith('file:///')) {
      final item = fs.resolve(word.startsWith('file:///') ? word.substring(8) : word);
      if (item != null && fs.available(item)) return file(item);
      return word;
    }
    if (RegExp(
      r'^(?:https?://|[a-z][a-z0-9+.-]*://|www\.|[a-z0-9-]+\.(?:com|cn|net|org|dev)(?:/|$))',
      caseSensitive: false,
    ).hasMatch(word)) {
      return word;
    }
    return search(word);
  }

  void _fileChange() {
    _files.clear();
    if (tabs.any(
      (t) =>
          t.route.startsWith('edge://file/') ||
          t.route.startsWith('edge://search') ||
          t.route == favorites ||
          t.route == history,
    )) {
      notifyListeners();
    }
  }

  /// 外部帮助或文件关联不覆盖正在阅读的文档。重复打开时切到原页签。
  void _receive() {
    final page = instance.route.value;
    if (page == null) return;
    instance.route.value = null;
    final next = _resolve(page);
    final existing = tabs.where((t) => t.route == next).firstOrNull;
    if (existing != null) {
      select(existing);
    } else if (route == home && !current.canBack && !current.canForward) {
      go(next);
    } else {
      add(next);
    }
  }

  void _record() {
    if (!session.prefs.keepSearchHistory ||
        route == home ||
        route == history ||
        route == favorites ||
        !route.startsWith('edge://')) {
      return;
    }
    final values = session.pageHistory..removeWhere((visit) => visit.route == route);
    values.insert(0, (route: route, time: session.localNow));
    if (values.length > 100) values.removeLast();
  }

  void _insert(String page) {
    current = BrowserTab(++_serial, page);
    tabs.add(current);
    _record();
  }

  void add([String page = home]) {
    _insert(page);
    notifyListeners();
  }

  void select(BrowserTab tab) {
    if (!tabs.contains(tab)) return;
    current = tab;
    notifyListeners();
  }

  void reorder(BrowserTab tab, int index) {
    if (index < 0 || index >= tabs.length || !tabs.remove(tab)) return;
    tabs.insert(index, tab);
    notifyListeners();
  }

  void close(BrowserTab tab) {
    final index = tabs.indexOf(tab);
    if (index < 0) return;
    if (tabs.length == 1) {
      instance.window.close();
      return;
    }
    tabs.removeAt(index);
    _closed.add((index: index, tab: tab));
    if (_closed.length > 12) _closed.removeAt(0);
    if (tab == current) current = tabs[index.clamp(0, tabs.length - 1)];
    notifyListeners();
  }

  void reopen() {
    if (!canReopen) return;
    final last = _closed.removeLast();
    current = last.tab;
    tabs.insert(last.index.clamp(0, tabs.length), current);
    notifyListeners();
  }

  void navigate(String word) => go(_resolve(word));

  void go(String page) {
    current._go(page);
    _record();
    notifyListeners();
  }

  void step(int offset) {
    if (offset < 0 && !current.canBack || offset > 0 && !current.canForward) return;
    current._cursor += offset.sign;
    notifyListeners();
  }

  void zoom(double amount) {
    current.zoom = amount == 0 ? 1 : ((current.zoom + amount) * 10).round().clamp(5, 20) / 10;
    notifyListeners();
  }

  void reload() {
    revision++;
    _files.clear();
    notifyListeners();
  }

  void bookmark([String? page]) {
    final target = page ?? route;
    if (!saved.remove(target)) saved.insert(0, target);
    notifyListeners();
  }

  void clearHistory([String? page]) {
    session.pageHistory.removeWhere((e) => page == null || e.route == page);
    if (page == null) _closed.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    instance.route.removeListener(_receive);
    fs.removeListener(_fileChange);
    _files.clear();
    super.dispose();
  }
}
