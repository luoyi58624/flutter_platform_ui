import 'dart:collection';

import 'package:win_ui/win_ui.dart' show WinTileSize;

import 'catalog.dart';

/// 组的身份不依赖标题。允许多个未命名组；从组中移走最后一块磁贴时才移除该组。
class StartGroup {
  StartGroup._(this._name, this._items);
  String _name;
  String get name => _name;
  final List<DeskApp> _items;
  List<DeskApp> get items => UnmodifiableListView(_items);
}

/// 开始菜单、搜索和“设置”读取同一份固定项。调整尺寸、重排和跨组移动不会清空动态磁贴设置。
class StartPins {
  final _groups = [
    StartGroup._('高效工作', [.calendar, .photos, .edge, .notepad, .calculator, .settings]),
    StartGroup._('探索', [.explorer, .tasks, .terminal]),
  ];
  final _sizes = <DeskApp, WinTileSize>{};
  final _paused = <DeskApp>{};

  List<StartGroup> get groups => UnmodifiableListView(_groups);
  Iterable<DeskApp> get apps => _groups.expand((group) => group._items);
  StartGroup? groupOf(DeskApp app) => _groups.where((g) => g._items.contains(app)).firstOrNull;
  WinTileSize sizeOf(DeskApp app) => _sizes[app] ?? .medium;
  bool live(DeskApp app) => !_paused.contains(app);

  void resize(DeskApp app, WinTileSize size) {
    if (apps.contains(app)) _sizes[app] = size;
  }

  void toggleLive(DeskApp app) {
    if (apps.contains(app) && !_paused.remove(app)) _paused.add(app);
  }

  void pin(DeskApp app, bool pinned) {
    if (pinned == apps.contains(app)) return;
    if (pinned) {
      move(app, to: _groups.lastOrNull);
    } else {
      final group = groupOf(app)!;
      group._items.remove(app);
      if (group._items.isEmpty) _groups.remove(group);
      _forget(app);
    }
  }

  void _forget(DeskApp app) {
    _sizes.remove(app);
    _paused.remove(app);
  }

  void unpinGroup(StartGroup group) {
    if (!_groups.remove(group)) return;
    group._items.forEach(_forget);
    group._items.clear();
  }

  void rename(StartGroup group, String name) {
    if (_groups.contains(group)) group._name = name.trim();
  }

  void reorder(StartGroup group, int index) {
    if (!_groups.remove(group)) return;
    _groups.insert(index.clamp(0, _groups.length), group);
  }

  /// 未指定组时单独建组。落在磁贴上时使用目标的最终索引，向后拖动不需要越过下一块。
  /// 即使拖动期间卸载了目标应用、删除了组，旧目标也不会吞掉正在移动的磁贴。
  void move(DeskApp app, {StartGroup? to, DeskApp? target}) {
    if (to != null && !_groups.contains(to)) return;
    final index = target == null ? null : to?._items.indexOf(target);
    if (target != null && (index == null || index < 0 || target == app)) return;
    final from = groupOf(app);
    if (from != null) {
      from._items.remove(app);
      if (from != to && from._items.isEmpty) _groups.remove(from);
    }
    if (to == null) {
      _groups.add(StartGroup._('', [app]));
    } else {
      final items = to._items;
      items.insert((index ?? items.length).clamp(0, items.length), app);
    }
  }
}
