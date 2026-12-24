import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import '../../components/index.dart' show ComponentProvider;
import '../../cores/div/index.dart'
    show Event, KeyEventDetails, Semantics, Style, Transform, Transition, TransitionField, Div;
import '../../cores/icon/index.dart' show Icon;
import '../../cores/scroll/internal/two_axis_scroll.dart' show TwoAxisScroll;
import '../../official_widgets.dart';

import 'controller.dart';
import 'event.dart';
import 'item.dart';
import 'style.dart';
import 'width.dart';

/// 双轴滚动的虚拟树，按固定行高挂载视口附近的展开节点。
///
/// [controller] 持有数据与状态，[style] 决定尺寸和外观，[event] 接收用户交互。
/// 默认仅提供布局和展开指示，不注入主题色、悬停、选中或焦点装饰。
/// 控制器由调用方持有，卸载树之后再释放。
class Tree extends StatefulWidget {
  /// 创建树视图。
  const Tree({
    super.key,
    required this.controller,
    this.style = const TreeStyle(),
    this.event = const TreeEvent(),
    this.builder,
    this.expandOnTap = false,
  });

  /// 数据、展开、单选和两个方向的滚动位置。
  final TreeController controller;

  /// 行高、缩进、树与行的外观。
  final TreeStyle style;

  /// 用户交互回调。
  final TreeEvent event;

  /// 在节点行的样式上下文中构建内容；返回 null 时使用节点 label。
  final Widget? Function(BuildContext context, TreeItem node)? builder;

  /// 激活分支时切换展开；启用后不再等待或处理行双击，适合移动端。
  final bool expandOnTap;

  @override
  State<Tree> createState() => _TreeViewState();
}

class _TreeViewState extends State<Tree> {
  final _widths = TreeWidths();
  final _focus = FocusNode(debugLabel: 'Tree');
  List<({TreeItem node, int depth})>? _rows;
  List<TreeItem>? _items;
  bool _clampScheduled = false;

  TreeController get _controller => widget.controller;
  FocusNode get _focusNode => _controller.focusNode ?? _focus;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _widths.clear();
  }

  @override
  void didUpdateWidget(Tree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != _controller) {
      oldWidget.controller.removeListener(_changed);
      _controller.addListener(_changed);
      _rows = null;
      _items = null;
      _widths.clear();
    }
    if (oldWidget.builder != widget.builder) {
      // 内容构建器变化后，离屏行的历史宽度也不再可信。
      _widths.clear();
      _scheduleClamp();
    }
    if (oldWidget.style != widget.style) {
      if (_affectsWidth(oldWidget.style, widget.style)) _widths.clear();
      _scheduleClamp();
    }
  }

  /// 行样式声明省略或裁剪时，行内容限制在视口宽度内截断。
  static bool _fits(TreeStyle style) {
    final overflow = style.row.textOverflow ?? style.tree.textOverflow;
    return overflow != null && overflow != TextOverflow.visible;
  }

  /// 只改颜色等绘制属性时保留已测宽度，焦点或主题切换不会让横向范围先缩回视口再长出。
  ///
  /// 挂载中的行随样式更新重新测量；这里只决定滚出视口的旧宽度是否仍然可信。
  static bool _affectsWidth(TreeStyle a, TreeStyle b) {
    if (a.indent != b.indent || a.rowPadding != b.rowPadding || a.expand != b.expand || _fits(a) != _fits(b)) {
      return true;
    }
    for (final (x, y) in [(a.tree, b.tree), (a.row, b.row)]) {
      if (x.iconSize != y.iconSize) return true;
      if (Style.toTextStyle(x).compareTo(Style.toTextStyle(y)) == RenderComparison.layout) return true;
    }
    return false;
  }

  void _changed() => setState(() {});

  void _scheduleClamp() {
    if (_clampScheduled) return;
    _clampScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _clampScheduled = false;
      if (!mounted) return;
      // 数据替换可能紧接 jumpTo；此时滚动物理会保留人为位移，需按新范围重新约束。
      for (final scroll in [_controller.horizontalController, _controller.verticalController]) {
        if (!scroll.hasClients || !scroll.position.hasContentDimensions) continue;
        final position = scroll.position;
        final target = position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
        if (target != position.pixels) scroll.jumpTo(target);
      }
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _focus.dispose();
    _widths.dispose();
    super.dispose();
  }

  void _select(TreeItem node) {
    if (node.disabled) return;
    _focusNode.requestFocus();
    if (_controller.selectedKey == node.value) return;
    _controller.selectedKey = node.value;
    widget.event.onSelected?.call(node);
  }

  void _activate(TreeItem node) {
    if (node.disabled) return;
    _select(node);
    if (widget.expandOnTap) _expand(node, !_controller.isExpanded(node.value));
    widget.event.onNodeTap?.call(node);
  }

  void _expand(TreeItem node, bool expanded) {
    if (node.disabled || node.children.isEmpty || _controller.isExpanded(node.value) == expanded) return;
    _focusNode.requestFocus();
    if (expanded) {
      _controller.expand(node.value);
    } else {
      _controller.collapse(node.value);
    }
    widget.event.onExpansionChanged?.call(node, expanded);
  }

  void _reveal(int index) {
    final scroll = _controller.verticalController;
    if (!scroll.hasClients) return;
    final position = scroll.position;
    final top = index * widget.style.rowHeight;
    final bottom = top + widget.style.rowHeight;
    final target = top < position.pixels
        ? top
        : bottom > position.pixels + position.viewportDimension
        ? bottom - position.viewportDimension
        : position.pixels;
    scroll.jumpTo(target.clamp(position.minScrollExtent, position.maxScrollExtent));
  }

  void _handleKey(KeyEventDetails event) {
    if (!_focusNode.hasPrimaryFocus) return;
    final rows = _controller.visibleNodes;
    if (rows.isEmpty) return;
    final key = event.logicalKey;
    final selected = _controller.selectedKey;
    var index = selected == null ? null : _controller.visibleIndexOf(selected);
    // 收起分支保留隐藏子节点的选择，键盘导航从最近的可见祖先继续。
    var ancestor = selected == null ? null : _controller.parentOf(selected);
    while (index == null && ancestor != null) {
      index = _controller.visibleIndexOf(ancestor.value);
      ancestor = _controller.parentOf(ancestor.value);
    }
    final current = index == null ? null : rows[index].node;
    int? available(int start, int step) {
      for (var i = start; i >= 0 && i < rows.length; i += step) {
        if (!rows[i].node.disabled) return i;
      }
      return null;
    }

    int? target;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final expandKey = rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight;
    final collapseKey = rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;
    if (key == LogicalKeyboardKey.arrowDown) {
      target = available(math.min((index ?? -1) + 1, rows.length - 1), 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      target = available(math.max((index ?? 1) - 1, 0), -1);
    } else if (key == LogicalKeyboardKey.home) {
      target = available(0, 1);
    } else if (key == LogicalKeyboardKey.end) {
      target = available(rows.length - 1, -1);
    } else if (key == expandKey && current != null) {
      if (!_controller.isExpanded(current.value)) {
        _expand(current, true);
      } else if (!current.disabled && current.children.isNotEmpty) {
        // 展开键只进入直接子节点。按可见行向后查找会越过禁用分支，误选孙节点或兄弟。
        final child = current.children.where((node) => !node.disabled).firstOrNull;
        if (child != null) target = _controller.visibleIndexOf(child.value);
      }
    } else if (key == collapseKey && current != null) {
      if (_controller.isExpanded(current.value)) {
        _expand(current, false);
      } else {
        var parent = _controller.parentOf(current.value);
        while (parent != null && parent.disabled) {
          parent = _controller.parentOf(parent.value);
        }
        if (parent != null) target = _controller.visibleIndexOf(parent.value);
      }
    } else if ((key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) && current != null) {
      if (event.originalEvent is KeyDownEvent) _activate(current);
    } else {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
    if (target != null) {
      _select(rows[target].node);
      _reveal(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _controller.visibleNodes;
    if (!identical(_items, _controller.items)) {
      _items = _controller.items;
      _widths.clear();
    }
    if (!identical(_rows, rows)) {
      _rows = rows;
      _widths.retain({for (final row in rows) row.node.value});
      _scheduleClamp();
    }
    final style = widget.style;
    final rowStyle = const Style(userSelect: .none).merge(style.row);
    final expandStyle = Style(
      width: 24,
      height: style.rowHeight,
      alignment: .center,
      userSelect: .none,
    ).merge(style.expand);
    final fit = _fits(style);
    return Div(
      focusNode: _focusNode,
      event: Event(onKeyDown: _handleKey, onKeyRepeat: _handleKey),
      semantics: Semantics(container: true, explicitChildNodes: true),
      style: style.tree.merge(style.height == null ? null : Style(height: style.height)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedWidth) {
            throw FlutterError('Tree 需要有界宽度，请通过 Style.width 或 Expanded 限定视口。');
          }
          // 与表格一样按内容取高；有限高度下仍只挂载视口附近的行。
          return Div(
            style: Style(height: constraints.constrainHeight(rows.length * style.rowHeight)),
            child: TwoAxisScroll.sliver(
              horizontalController: _controller.horizontalController,
              verticalController: _controller.verticalController,
              contentWidth: _widths.contentWidth,
              widthListenable: _widths,
              scrollCacheExtent: ScrollCacheExtent.pixels(style.rowHeight * 2),
              slivers: [
                SliverFixedExtentList(
                  itemExtent: style.rowHeight,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _row(context, rows[index], rowStyle, expandStyle, fit),
                    childCount: rows.length,
                    addAutomaticKeepAlives: false,
                    findChildIndexCallback: (key) =>
                        key is ValueKey<Object> ? _controller.visibleIndexOf(key.value) : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, ({TreeItem node, int depth}) row, Style style, Style expandStyle, bool fit) {
    final node = row.node;
    final key = node.value;
    final branch = node.children.isNotEmpty;
    final expanded = _controller.isExpanded(key);
    final selected = _controller.selectedKey == key;
    final direction = Directionality.of(context);
    final rtl = direction == TextDirection.rtl;
    void toggle() => _expand(node, !expanded);
    final chevron = expandStyle.iconSize ?? 12.0;
    const motion = Duration(milliseconds: 150);
    return Div(
      key: ValueKey<Object>(key),
      selected: selected,
      disabled: node.disabled,
      style: style,
      event: Event(
        onTap: (_) => _activate(node),
        onDoubleTap: branch && !widget.expandOnTap ? (_) => _expand(node, !expanded) : null,
        onSecondaryTap: widget.event.onNodeSecondaryTap == null
            ? null
            : (event) {
                _select(node);
                widget.event.onNodeSecondaryTap!(node, event.globalPosition);
              },
      ),
      semantics: Semantics(
        container: true,
        properties: SemanticsProperties(
          label:
              node.semanticLabel ??
              switch (node.label) {
                String label => label,
                num label => '$label',
                _ => null,
              },
          enabled: !node.disabled,
          selected: selected,
          expanded: branch ? expanded : null,
          onTap: node.disabled ? null : () => _activate(node),
          onExpand: !node.disabled && branch && !expanded ? () => _expand(node, true) : null,
          onCollapse: !node.disabled && expanded ? () => _expand(node, false) : null,
        ),
      ),
      child: ExcludeSemantics(
        child: TreeRow(
          widths: _widths,
          nodeKey: key,
          padding: widget.style.rowPadding
              .add(EdgeInsetsDirectional.only(start: row.depth * widget.style.indent))
              .resolve(direction),
          fit: fit,
          textDirection: direction,
          lead: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              branch
                  ? Div(
                      disabled: node.disabled,
                      semantics: Semantics(
                        container: true,
                        mergeDescendants: true,
                        button: true,
                        enabled: !node.disabled,
                        onTap: node.disabled ? null : toggle,
                      ),
                      event: Event(
                        onTapDown: (event) => event.stopPropagation(),
                        onTap: (event) {
                          event.stopPropagation();
                          if (!event.defaultPrevented) toggle();
                        },
                        onDoubleTap: (event) => event.stopPropagation(),
                      ),
                      style: expandStyle,
                      // 同一个箭头转向阅读方向的下方，展开与收起之间连续过渡。
                      child: Div(
                        style: Style(
                          transform: expanded ? Transform.rotate(rtl ? -math.pi / 2 : math.pi / 2) : null,
                          transition: const [Transition.field(TransitionField.transform, motion, Curves.easeOut)],
                        ),
                        child: Builder(
                          builder: (context) => Div(
                            style: Style(
                              width: chevron,
                              height: chevron,
                              iconSize: chevron,
                              iconColor: expandStyle.iconColor ?? Div.of(context).textStyle.color,
                              alignment: .center,
                            ),
                            child: ComponentProvider.of(context).icons?.treeExpand,
                          ),
                        ),
                      ),
                    )
                  : Div(style: expandStyle),
              if (node.leading != null) ...[
                node.leading is IconData ? Icon(node.leading! as IconData) : Div(child: node.leading),
                const Div(style: Style(width: 6)),
              ],
            ],
          ),
          label: Builder(
            builder: (context) =>
                widget.builder?.call(context, node) ??
                Div(style: const Style(softWrap: false, maxLines: 1), child: node.label ?? ''),
          ),
        ),
      ),
    );
  }
}
