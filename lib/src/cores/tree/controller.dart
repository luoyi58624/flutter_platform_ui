import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../commons/models/menu.dart' show ElMenuModel;
import '../../official_widgets.dart' show FocusNode, ScrollController;

/// 树的数据、展开和单选状态。每个节点的 value 必须非空且在整棵树中唯一。

class ElTreeController extends ChangeNotifier {
  /// 创建树控制器；节点内容沿用菜单模型，状态按 value 保存。
  ElTreeController({
    List<ElMenuModel> items = const [],
    Iterable<Object> expandedKeys = const [],
    Object? selectedKey,
    this._focusNode,
  }) {
    _replace(items);
    _expanded.addAll(expandedKeys.where((key) => _nodes[key]?.children?.isNotEmpty ?? false));
    _selectedKey = _nodes.containsKey(selectedKey) ? selectedKey : null;
  }

  List<ElMenuModel> _items = const [];
  Map<Object, ElMenuModel> _nodes = {};
  Map<Object, Object?> _parents = {};
  final Set<Object> _expanded = {};
  Object? _selectedKey;
  FocusNode? _focusNode;

  List<({ElMenuModel node, int depth})>? _rows;
  Map<Object, int>? _indices;

  /// 横向滚动控制器，由本控制器创建和释放。
  final horizontalController = ScrollController();

  /// 纵向滚动控制器，由本控制器创建和释放。
  final verticalController = ScrollController();

  /// 整棵树共用的键盘焦点，由调用方释放；省略时由视图管理内部焦点。
  FocusNode? get focusNode => _focusNode;

  set focusNode(FocusNode? value) {
    if (identical(_focusNode, value)) return;
    _focusNode = value;
    notifyListeners();
  }

  /// 根节点列表。修改数据时重新赋值，不直接修改节点的 children。
  List<ElMenuModel> get items => _items;

  /// 替换数据，保留仍存在的节点的选择与展开状态。
  set items(List<ElMenuModel> value) {
    _replace(value);
    _expanded.removeWhere((key) => !(_nodes[key]?.children?.isNotEmpty ?? false));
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
  ElMenuModel? get selectedNode => _nodes[_selectedKey];

  /// 展开节点的只读集合。
  Set<Object> get expandedKeys => UnmodifiableSetView(_expanded);

  /// 批量替换展开集合，忽略不存在的值和叶子节点。
  set expandedKeys(Iterable<Object> value) {
    final next = value.where((key) => _nodes[key]?.children?.isNotEmpty ?? false).toSet();
    if (setEquals(next, _expanded)) return;
    _expanded
      ..clear()
      ..addAll(next);
    _invalidate();
  }

  /// 判断节点是否展开。
  bool isExpanded(Object key) => _expanded.contains(key);

  /// 展开一个分支，忽略叶子和不存在的节点。
  void expand(Object key) {
    if ((_nodes[key]?.children?.isNotEmpty ?? false) && _expanded.add(key)) _invalidate();
  }

  /// 收起分支，保留后代的展开状态，便于再次打开时恢复。
  void collapse(Object key) {
    if (_expanded.remove(key)) _invalidate();
  }

  /// 切换分支展开状态。
  void toggleExpansion(Object key) => isExpanded(key) ? collapse(key) : expand(key);

  /// 展开所有分支。
  void expandAll() => expandedKeys = _nodes.keys;

  /// 收起所有分支。
  void collapseAll() => expandedKeys = const [];

  /// 按稳定值查找节点。
  ElMenuModel? nodeFor(Object key) => _nodes[key];

  /// 查找父节点；根节点返回 null。
  ElMenuModel? parentOf(Object key) => _nodes[_parents[key]];

  /// 当前展开后的行投影；不构建任何 Widget，滚动时复用这一份投影。
  List<({ElMenuModel node, int depth})> get visibleNodes {
    if (_rows != null) return _rows!;
    final rows = <({ElMenuModel node, int depth})>[];
    final stack = <({Iterator<ElMenuModel> nodes, int depth})>[(nodes: _items.iterator, depth: 0)];
    // 迭代深度优先遍历，深目录也不消耗 Dart 调用栈。
    while (stack.isNotEmpty) {
      final frame = stack.last;
      if (!frame.nodes.moveNext()) {
        stack.removeLast();
        continue;
      }
      final node = frame.nodes.current;
      rows.add((node: node, depth: frame.depth));
      if (_expanded.contains(node.value)) stack.add((nodes: node.children!.iterator, depth: frame.depth + 1));
    }
    _rows = List.unmodifiable(rows);
    _indices = {for (var i = 0; i < rows.length; i++) rows[i].node.value!: i};
    return _rows!;
  }

  /// 节点在展开后列表中的下标；隐藏或不存在时返回 null。
  int? visibleIndexOf(Object key) {
    visibleNodes;
    return _indices![key];
  }

  void _invalidate() {
    _rows = null;
    _indices = null;
    notifyListeners();
  }

  void _replace(List<ElMenuModel> items) {
    final nodes = <Object, ElMenuModel>{};
    final parents = <Object, Object?>{};
    final stack = <({Iterator<ElMenuModel> nodes, Object? parent})>[(nodes: items.iterator, parent: null)];
    while (stack.isNotEmpty) {
      final frame = stack.last;
      if (!frame.nodes.moveNext()) {
        stack.removeLast();
        continue;
      }
      final node = frame.nodes.current;
      final key = node.value;
      if (key == null || nodes.containsKey(key) || node.isDivider || node.isGroup) {
        throw ArgumentError('ElTreeView 节点必须是具有非空、唯一 value 的普通 ElMenuModel：$key');
      }
      nodes[key] = node;
      parents[key] = frame.parent;
      if (node.children?.isNotEmpty == true) stack.add((nodes: node.children!.iterator, parent: key));
    }
    _items = List.unmodifiable(items);
    _nodes = nodes;
    _parents = parents;
  }

  @override
  void dispose() {
    horizontalController.dispose();
    verticalController.dispose();
    super.dispose();
  }
}
