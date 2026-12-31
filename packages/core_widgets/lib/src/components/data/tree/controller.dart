import 'dart:collection';

import 'package:core_widgets/cores.dart' show ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart';

import 'item.dart';

/// 树的数据、展开和单选状态。每个节点的 [TreeItem.value] 必须在整棵树中唯一。
class TreeController extends ChangeNotifier {
  /// 创建树控制器；初始展开值和选中值按节点的 [TreeItem.value] 匹配。
  TreeController({
    List<TreeItem> items = const [],
    Iterable<Object> expandedKeys = const [],
    Object? selectedKey,
    this._focusNode,
  }) {
    _replace(items);
    _expanded.addAll(expandedKeys.where(_canExpand));
    _selectedKey = _nodes.containsKey(selectedKey) ? selectedKey : null;
  }

  List<TreeItem> _items = const [];
  Map<Object, _TreeEntry> _nodes = {};
  bool _rootLeading = false;
  final Set<Object> _expanded = {};
  Object? _selectedKey;
  FocusNode? _focusNode;

  _Projection? _rows;
  ({_Projection rows, _TreeEntry branch})? _patch;

  final _views = <GlobalKey<ScrollState>>{};

  /// 最近挂载的树视口。未挂载时为 null；位置和运动始终由视图自身管理。
  ScrollState? get scrollState => _views.lastOrNull?.currentState;

  /// 整棵树共用的键盘焦点，由调用方释放；省略时由视图管理内部焦点。
  FocusNode? get focusNode => _focusNode;

  set focusNode(FocusNode? value) {
    if (identical(_focusNode, value)) return;
    _focusNode = value;
    notifyListeners();
  }

  /// 根节点列表。修改数据时重新赋值，不直接修改节点的 children。
  List<TreeItem> get items => _items;

  /// 替换数据，保留仍存在的节点的选择与展开状态。
  set items(List<TreeItem> value) {
    _replace(value);
    _expanded.removeWhere((key) => !_canExpand(key));
    if (!_nodes.containsKey(_selectedKey)) _selectedKey = null;
    _invalidate();
  }

  /// 当前选中值；null 表示未选择。
  Object? get selectedKey => _selectedKey;

  /// 程序切换选中节点，不触发组件的用户交互回调。
  set selectedKey(Object? value) {
    if (value != null && !_nodes.containsKey(value)) throw ArgumentError.value(value, 'selectedKey', '节点不存在');
    if (_selectedKey == value) return;
    _selectedKey = value;
    notifyListeners();
  }

  /// 当前选中节点，即使其祖先已收起也保留选择。
  TreeItem? get selectedNode => _nodes[_selectedKey]?.row.node;

  /// 展开节点的只读集合。
  Set<Object> get expandedKeys => UnmodifiableSetView(_expanded);

  /// 批量替换展开集合，忽略不存在的值和叶子节点。
  set expandedKeys(Iterable<Object> value) {
    final next = value.where(_canExpand).toSet();
    if (setEquals(next, _expanded)) return;
    _expanded
      ..clear()
      ..addAll(next);
    _invalidate();
  }

  /// 判断节点是否展开。
  bool isExpanded(Object key) => _expanded.contains(key);

  bool _canExpand(Object key) => _nodes[key]?.row.node.children.isNotEmpty ?? false;

  /// 展开一个分支，忽略叶子和不存在的节点。
  void expand(Object key) {
    if (_canExpand(key) && _expanded.add(key)) _invalidate(key);
  }

  /// 收起分支，保留后代的展开状态，便于再次打开时恢复。
  void collapse(Object key) {
    if (_expanded.remove(key)) _invalidate(key);
  }

  /// 切换分支展开状态。
  void toggleExpansion(Object key) => isExpanded(key) ? collapse(key) : expand(key);

  /// 展开所有分支。
  void expandAll() => expandedKeys = _nodes.keys;

  /// 收起所有分支。
  void collapseAll() => expandedKeys = const [];

  /// 按稳定值查找节点。
  TreeItem? nodeFor(Object key) => _nodes[key]?.row.node;

  /// 查找父节点；根节点返回 null。
  TreeItem? parentOf(Object key) => _nodes[key]?.parent?.row.node;

  /// 同组只要有前缀，缺少前缀的兄弟行也为图标留位。建索引时一并记录，不额外扫描子树。
  @internal
  bool reservesLeading(Object key) => _nodes[key]?.parent?.hasLeading ?? _rootLeading;

  /// 当前展开后的行投影；不构建任何 Widget，滚动时复用这一份投影。
  List<({TreeItem node, int depth})> get visibleNodes {
    if (_rows != null) return _rows!;
    final patch = _patch;
    _patch = null;
    if (patch == null) return _rows = _Projection(_flatten(_items));

    // 一次开合只插入或移除分支下连续的一段。旧列表保留给持有快照的调用方；
    // 新列表直接复制入口引用，不逐项按业务键重新查表，也不递归构建未变化的目录。
    final old = patch.rows.entries;
    final parent = patch.branch;
    final start = parent.index + 1;
    final expanding = _expanded.contains(parent.row.node.value);
    final added = expanding ? _flatten(parent.row.node.children) : const <_TreeEntry>[];
    var end = start;
    if (!expanding) {
      while (end < old.length && old[end].row.depth > parent.row.depth) {
        end++;
      }
    }
    final length = old.length - (end - start) + added.length;
    final next = List<_TreeEntry>.filled(length, parent)
      ..setRange(0, start, old)
      ..setRange(start, start + added.length, added)
      ..setRange(start + added.length, length, old, end);
    for (var i = start; i < next.length; i++) {
      next[i].index = i;
    }
    return _rows = _Projection(next, previous: patch.rows.stamp, start: start);
  }

  List<_TreeEntry> _flatten(List<TreeItem> items) {
    final rows = <_TreeEntry>[];
    final stack = [items.iterator];
    // 迭代深度优先遍历，深目录也不消耗 Dart 调用栈。
    while (stack.isNotEmpty) {
      final nodes = stack.last;
      if (!nodes.moveNext()) {
        stack.removeLast();
        continue;
      }
      final node = nodes.current;
      final entry = _nodes[node.value]!;
      entry.index = rows.length;
      rows.add(entry);
      if (node.children.isNotEmpty && _expanded.contains(node.value)) stack.add(node.children.iterator);
    }
    return rows;
  }

  /// 节点在展开后列表中的下标；隐藏或不存在时返回 null。
  int? visibleIndexOf(Object key) {
    final entry = _nodes[key];
    if (entry == null) return null;
    final rows = visibleNodes;
    final index = entry.index;
    // 折叠后不遍历整棵隐藏子树清下标；校验当前槽位，不能把接替者当成旧节点。
    return index >= 0 && index < rows.length && identical(rows[index].node, entry.row.node) ? index : null;
  }

  /// 延迟到读取时再更新。两次读取之间发生多次变更，合并为一次完整投影。
  void _invalidate([Object? key]) {
    final rows = _rows;
    if (key != null && rows != null) {
      final branch = _nodes[key]!;
      if (visibleIndexOf(key) == null) {
        // 隐藏分支只改变展开记录；不影响当前视图，监听者仍能读到新的 expandedKeys。
        notifyListeners();
        return;
      }
      _patch = (rows: rows, branch: branch);
    } else {
      _patch = null;
    }
    _rows = null;
    notifyListeners();
  }

  /// 先构建整棵树的索引，发现重复值或循环引用时保留原有数据和状态。
  void _replace(List<TreeItem> items) {
    final nodes = <Object, _TreeEntry>{};
    var rootLeading = false;
    final stack = <({Iterator<TreeItem> nodes, _TreeEntry? parent})>[(nodes: items.iterator, parent: null)];
    while (stack.isNotEmpty) {
      final frame = stack.last;
      if (!frame.nodes.moveNext()) {
        stack.removeLast();
        continue;
      }
      final node = frame.nodes.current;
      final key = node.value;
      if (nodes.containsKey(key)) throw ArgumentError.value(key, 'value', '树节点的 value 必须全树唯一');
      final parent = frame.parent;
      final entry = nodes[key] = _TreeEntry(node, parent);
      if (node.leading != null) {
        if (parent == null) {
          rootLeading = true;
        } else {
          parent.hasLeading = true;
        }
      }
      if (node.children.isNotEmpty) stack.add((nodes: node.children.iterator, parent: entry));
    }
    _items = List.unmodifiable(items);
    _nodes = nodes;
    _rootLeading = rootLeading;
  }
}

/// 仅供本包的树视图登记真实视口。复用数据时，各棵树仍独立滚动和处理键盘。
extension TreeViewAttachment on TreeController {
  void attachView(GlobalKey<ScrollState> key) => _views.add(key);

  void detachView(GlobalKey<ScrollState> key) => _views.remove(key);
}

/// 行内容通过常数时间的下标读取。旧快照只投影不变的行，绝不暴露入口的可变下标。
class _Projection extends UnmodifiableListView<({TreeItem node, int depth})> {
  _Projection(this.entries, {this.previous, this.start = 0}) : super(entries.map((e) => e.row));

  final List<_TreeEntry> entries;
  final int start;
  // 仅记身份，不持有上一版列表或形成快照链。
  final Object stamp = Object();
  final Object? previous;
}

/// 仅供同包树视图同步测量槽位；若视图跳过了一版投影则必须按业务键迁移。
extension TreeProjectionChange on List<({TreeItem node, int depth})> {
  ({int start, int delta})? shiftFrom(List<({TreeItem node, int depth})> before) {
    final current = this;
    if (current is! _Projection || before is! _Projection || !identical(current.previous, before.stamp)) return null;
    return (start: current.start, delta: current.length - before.length);
  }
}

/// 同一份数据的父子关系和深度不随展开改变。重排时只刷新可见下标，
/// 复用原来的只读行，不给每次展开再建一张全量键表。
class _TreeEntry {
  _TreeEntry(TreeItem node, this.parent) : row = (node: node, depth: (parent?.row.depth ?? -1) + 1);

  final _TreeEntry? parent;
  final ({TreeItem node, int depth}) row;
  int index = -1;
  bool hasLeading = false;
}
