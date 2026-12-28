import 'dart:async' show Timer;
import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import 'controller.dart';
import 'item.dart';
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
    this.expandIcon,
    this.event = const TreeEvent(),
    this.builder,
    this.labelTooltip,
    this.expandOnTap = false,
    this.immediateTap = false,
  });

  /// 数据、展开、单选和两个方向的滚动位置。
  final TreeController controller;

  /// 行高、缩进、树与行的外观。
  final TreeStyle style;

  /// 收起时指向下一级的标记。默认使用内联矢量图；替换图标时应支持随文字方向镜像。
  /// 展开时树负责将图标转向下方，图标本身不接管焦点或语义。
  final Object? expandIcon;

  /// 用户交互回调。
  final TreeEvent event;

  /// 在节点行的样式上下文中构建内容；返回 null 时使用节点 label。
  final Widget? Function(BuildContext context, TreeItem node)? builder;

  /// 为省略的默认文本标签提供手动提示。将 key 交给提示弹层，关闭其自动触发。
  /// 只有鼠标停留或键盘定位的行会使用它；自定义内容自行决定是否提供提示。
  final Widget Function(GlobalKey<PopupState> key, String text, Widget child)? labelTooltip;

  /// 激活分支时切换展开；启用后不再等待或处理行双击，适合移动端。
  final bool expandOnTap;

  /// 分支同时支持单击和双击时，首击确认即选中，第二次按下即展开或收起，不再等待抬起。
  /// 默认等待双击判定结束，适用于单击和双击必须互斥的场景。
  final bool immediateTap;

  @override
  State<Tree> createState() => _TreeViewState();
}

class _TreeViewState extends State<Tree> {
  final _widths = TreeWidths();
  final _focus = FocusNode(debugLabel: 'Tree');
  List<({TreeItem node, int depth})>? _rows;
  List<TreeItem>? _items;
  bool _clampScheduled = false;

  // 控制器的纯选中通知不会改变行结构。复用视口，避免重新创建整个 sliver 及可见行。
  Widget? _viewport;
  double? _labelReserve;
  Timer? _delay;
  Object? _hovered, _preview;
  late final _labelKey = GlobalKey();
  late final _popupKey = GlobalKey<PopupState>();

  TreeController get _controller => widget.controller;
  FocusNode get _focusNode => _controller.focusNode ?? _focus;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
    _controller.horizontalController.addListener(_dismissPreview);
    _controller.verticalController.addListener(_dismissPreview);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resetPreview();
    _viewport = null;
    _widths.clear();
  }

  @override
  void didUpdateWidget(Tree oldWidget) {
    super.didUpdateWidget(oldWidget);
    _viewport = null;
    final resize = oldWidget.style != widget.style && _affectsWidth(oldWidget.style, widget.style);
    if (resize ||
        oldWidget.controller != _controller ||
        oldWidget.labelTooltip != widget.labelTooltip ||
        oldWidget.builder != widget.builder) {
      _resetPreview();
    }
    if (oldWidget.controller != _controller) {
      oldWidget.controller.removeListener(_changed);
      oldWidget.controller.horizontalController.removeListener(_dismissPreview);
      oldWidget.controller.verticalController.removeListener(_dismissPreview);
      _controller.addListener(_changed);
      _controller.horizontalController.addListener(_dismissPreview);
      _controller.verticalController.addListener(_dismissPreview);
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
      if (resize) _widths.clear();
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
    if (a.indent != b.indent || a.rowPadding != b.rowPadding || _fits(a) != _fits(b)) return true;
    // 展开按钮的配色和悬停背景随主题变化，但不应丢弃已滚出视口的深层行。
    for (final (x, y) in [(a.tree, b.tree), (a.row, b.row), (a.expand, b.expand)]) {
      if (identical(x, y)) continue;
      if (x.iconSize != y.iconSize ||
          x.width != y.width ||
          x.minWidth != y.minWidth ||
          x.maxWidth != y.maxWidth ||
          x.padding != y.padding ||
          x.margin != y.margin ||
          x.widthFactor != y.widthFactor ||
          x.aspectRatio != y.aspectRatio) {
        return true;
      }
      if (Style.toTextStyle(x).compareTo(Style.toTextStyle(y)) == RenderComparison.layout) return true;
    }
    return false;
  }

  void _changed() {
    _resetPreview();
    _widths.cancelReveal();
    setState(() {});
  }

  void _resetPreview() {
    if (_preview != null) _popupKey.currentState?.setPreviewEscape(null);
    _delay?.cancel();
    _delay = null;
    _hovered = _preview = null;
  }

  void _dismissPreview() {
    final visible = _preview != null;
    _resetPreview();
    if (visible && mounted) setState(() {});
  }

  /// 一棵树共用一次等待。复用标签本身的排版结果，不重测文字，不在虚拟行中预挂弹层。
  void _previewAfterPause(TreeItem node, {bool hover = false}) {
    if (hover && _hovered == node.value) return;
    _dismissPreview();
    if (widget.labelTooltip == null || node.label is! String || !_fits(widget.style)) return;
    if (hover) _hovered = node.value;
    _delay = Timer(const Duration(milliseconds: 500), () {
      _delay = null;
      if (!mounted || (!hover && !_focusNode.hasPrimaryFocus)) return;
      setState(() => _preview = node.value);
      WidgetsBinding.instance.addPostFrameCallback(_syncPreview);
    });
  }

  /// 视口拉宽后即使整棵树没有重建，也要按新约束复核标签。
  void _syncPreview(Duration _) {
    if (!mounted || _preview == null) return;
    final label = _labelKey.currentContext?.findRenderObject();
    if (label is RenderDiv && label.content?.clipsHitBounds == true) {
      final popup = _popupKey.currentState;
      if (popup == null || popup.isOpen) return;
      popup.open();
      if (popup.isOpen) popup.setPreviewEscape(_escapePreview);
    } else {
      // 短标签和自定义行不留下休眠弹层。同一行内继续移动也不重新计时。
      setState(() => _preview = null);
    }
  }

  /// 已显式关闭的文件名等到离开本行才重新计时，不能因鼠标微移覆盖邻行。
  void _escapePreview() {
    final hovered = _hovered;
    _dismissPreview();
    _hovered = hovered;
  }

  void _scheduleClamp() {
    if (_clampScheduled) return;
    _clampScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _clampScheduled = false;
      if (!mounted) return;
      // 数据替换可能紧接 jumpTo；此时滚动物理会保留人为位移，需按新范围重新约束。
      for (final scroll in [_controller.horizontalController, _controller.verticalController]) {
        if (!scroll.attached || !scroll.position.hasDimensions) continue;
        final position = scroll.position;
        final target = position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
        if (target != position.pixels) scroll.jumpTo(target);
      }
    });
  }

  @override
  void dispose() {
    _resetPreview();
    _controller.removeListener(_changed);
    _controller.horizontalController.removeListener(_dismissPreview);
    _controller.verticalController.removeListener(_dismissPreview);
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
    if (!scroll.attached) return;
    final position = scroll.position;
    final top = index * widget.style.rowHeight;
    final bottom = top + widget.style.rowHeight;
    final target = top < position.pixels
        ? top
        : bottom > position.pixels + position.viewportDimension
        ? bottom - position.viewportDimension
        : position.pixels;
    final offset = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (offset != position.pixels) scroll.jumpTo(offset);

    final data = _controller;
    final key = data.selectedKey;
    if (key == null) return;
    final horizontal = data.horizontalController;
    final row = data.visibleIndexOf(key);
    if (horizontal.attached && row != null && identical(_rows, data.visibleNodes)) {
      _widths.reveal(row, data.visibleNodes[row].depth * widget.style.indent, horizontal.position, defer: true);
    }
    // 自定义内容可能在选中后改变宽度；仅此时才需再次定位。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widths.cancelReveal();
      if (!mounted || data != _controller || key != data.selectedKey || !_focusNode.hasPrimaryFocus) return;
      final current = data.visibleIndexOf(key);
      if (current == null || !data.horizontalController.attached) return;
      _widths.reveal(
        current,
        data.visibleNodes[current].depth * widget.style.indent,
        data.horizontalController.position,
      );
      // 整棵树可能随内容增高，实际滚动的是外层列表。只请求露出当前行，不让外层把整树对齐到起点。
      if (!scroll.attached) return;
      final viewport = scroll.position.context.findRenderObject();
      if (viewport is RenderBox && viewport.attached && viewport.hasSize) {
        final height = widget.style.rowHeight;
        final rect = Rect.fromLTWH(0, current * height - scroll.offset, viewport.size.width, height);
        final visible = rect.intersect(Offset.zero & viewport.size);
        if (!visible.isEmpty) viewport.showOnScreen(rect: visible);
      }
      if (widget.labelTooltip != null) _previewAfterPause(data.visibleNodes[current].node);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _handleKey(KeyEventDetails event) {
    if (!_focusNode.hasPrimaryFocus) return;
    if (event.logicalKey == LogicalKeyboardKey.escape && _delay != null) _dismissPreview();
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
    _dismissPreview();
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
    final previous = _rows;
    if (!identical(previous, rows)) {
      _rows = rows;
      _viewport = null;
      if (previous != null) {
        _widths.remap((i) => _controller.visibleIndexOf(previous[i].node.value), shift: rows.shiftFrom(previous));
      }
      _scheduleClamp();
    }
    final style = widget.style;
    final hints = widget.labelTooltip != null && _fits(style);
    final viewport = _TreeSelection(
      selected: _controller.selectedKey,
      preview: _preview,
      child: _viewport ??= _buildViewport(rows, style),
    );
    return Div(
      focusNode: _focusNode,
      event: Event(
        onKeyDown: _handleKey,
        onKeyRepeat: _handleKey,
        onPointerDown: hints ? (_) => _dismissPreview() : null,
        onFocus: hints
            ? (event) {
                if (event.focusReason != .keyboard) return;
                final selected = _controller.selectedKey;
                if (selected == null) return;
                final index = _controller.visibleIndexOf(selected);
                if (index != null) _reveal(index);
              }
            : null,
        onBlur: hints ? (_) => _dismissPreview() : null,
      ),
      semantics: const Semantics(container: true, explicitChildNodes: true),
      style: style.tree.merge(style.height == null ? null : Style(height: style.height)),
      child: viewport,
    );
  }

  Widget _buildViewport(List<({TreeItem node, int depth})> rows, TreeStyle style) {
    final rowStyle = const Style(userSelect: .none).merge(style.row);
    final expandStyle = Style(
      width: 24,
      height: style.rowHeight,
      alignment: .center,
      userSelect: .none,
    ).merge(style.expand);
    // 叶子没有可交互的展开控件。固定尺寸只留一个空盒，不为每行解析样式；
    // 百分比、表达式或外边距仍由 Div 处理，和同层分支对齐。
    final gap = switch ((expandStyle.width, expandStyle.height, expandStyle.margin)) {
      (num w, num h, null) when w.isFinite && h.isFinite && w >= 0 && h >= 0 => SizedBox(
        width: w.toDouble(),
        height: h.toDouble(),
      ),
      (final w, final h, final margin) => Div(
        style: Style(width: w, height: h, margin: margin),
      ),
    };
    final fit = _fits(style);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth) {
          throw FlutterError('Tree 需要有界宽度，请通过 Style.width 或 Expanded 限定视口。');
        }
        final width = constraints.maxWidth;
        if (_preview != null) WidgetsBinding.instance.addPostFrameCallback(_syncPreview);
        final reserve = fit ? math.min(style.labelReserve, math.max(48.0, width / 2)) : null;
        if (_labelReserve != reserve) {
          // 仅在有效预留宽度改变时作废旧页，拖动大窗口不会反复丢弃离屏行测量。
          _labelReserve = reserve;
          _widths.clear();
          _scheduleClamp();
        }
        final labelFit = reserve == null ? null : (width: width, reserve: reserve);
        // 与表格一样按内容取高；有限高度下仍只挂载视口附近的行。
        return Div(
          style: Style(height: constraints.constrainHeight(rows.length * style.rowHeight)),
          child: TwoAxisScroll.virtual(
            reverseHorizontal: Directionality.of(context) == TextDirection.rtl,
            horizontalController: _controller.horizontalController,
            verticalController: _controller.verticalController,
            contentWidth: _widths.contentWidth,
            widthListenable: _widths,
            scrollCacheExtent: ScrollCacheExtent.pixels(style.rowHeight * 2),
            segments: [
              VirtualList.builder(
                itemExtent: style.rowHeight,
                itemBuilder: (_, index) {
                  final row = rows[index];
                  // 订阅必须落在独立的行元素，不能用整个 sliver 共用的 builder context。
                  return Builder(
                    key: _SlotKey(row.node.value),
                    builder: (context) => _row(context, index, row, rowStyle, expandStyle, gap, labelFit),
                  );
                },
                itemCount: rows.length,
                addAutomaticKeepAlives: false,
                findChildIndexCallback: (key) => key is _SlotKey ? _controller.visibleIndexOf(key.value) : null,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    int index,
    ({TreeItem node, int depth}) row,
    Style style,
    Style expandStyle,
    Widget gap,
    TreeLabelFit? labelFit,
  ) {
    final node = row.node;
    final key = node.value;
    final branch = node.children.isNotEmpty;
    final doubleTap = branch && !widget.expandOnTap;
    final immediate = doubleTap && widget.immediateTap;
    final tapConfig = immediate ? const EventConfig(ignoreDoubleTapDelay: true) : null;
    final expanded = _controller.isExpanded(key);
    final selected = InheritedModel.inheritFrom<_TreeSelection>(context, aspect: key)!.selected == key;
    final hint = labelFit != null && widget.labelTooltip != null && node.label is String;
    final direction = Directionality.of(context);
    final rtl = direction == TextDirection.rtl;
    void toggle() => _expand(node, !_controller.isExpanded(key));
    final chevron = expandStyle.iconSize ?? 12.0;
    const motion = Duration(milliseconds: 150);
    return Div(
      key: ValueKey<Object>(key),
      selected: selected,
      disabled: node.disabled,
      style: style,
      event: Event(
        config: tapConfig,
        onPointerHover: hint ? (_) => _previewAfterPause(node, hover: true) : null,
        onPointerExit: hint
            ? (_) {
                if (_hovered == key) _dismissPreview();
              }
            : null,
        onTap: (e) {
          if (!immediate || e.tapCount <= 1) _activate(node);
        },
        onDoubleTapDown: immediate ? (_) => toggle() : null,
        onDoubleTap: doubleTap && !immediate ? (_) => toggle() : null,
        onSecondaryTap: widget.event.onNodeSecondaryTap == null
            ? null
            : (event) {
                _select(node);
                widget.event.onNodeSecondaryTap!(node, event.globalPosition);
              },
      ),
      semantics: Semantics(
        container: true,
        // 不能只清空行自己的动作：自定义编辑器可能另有独立语义节点。
        blockUserActions: node.disabled,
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
      child: TreeRow(
        widths: _widths,
        index: index,
        padding: widget.style.rowPadding
            .add(EdgeInsetsDirectional.only(start: row.depth * widget.style.indent))
            .resolve(direction),
        labelFit: labelFit,
        textDirection: direction,
        lead: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              branch
                  ? Div(
                      disabled: node.disabled,
                      selected: selected,
                      semantics: Semantics(
                        container: true,
                        mergeDescendants: true,
                        button: true,
                        enabled: !node.disabled,
                        onTap: node.disabled ? null : toggle,
                      ),
                      event: Event(
                        config: tapConfig,
                        onTapDown: (event) => event.stopPropagation(),
                        onTap: (event) {
                          event.stopPropagation();
                          if (!event.defaultPrevented && (!immediate || event.tapCount <= 1)) toggle();
                        },
                        // 行本身不识别双击时，箭头也要立即响应单击。
                        onDoubleTapDown: widget.expandOnTap ? null : (event) => event.stopPropagation(),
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
                            child: widget.expandIcon ?? PlatformIcons.current.treeExpand,
                          ),
                        ),
                      ),
                    )
                  : gap,
              if (_controller.reservesLeading(key)) ...[
                switch (node.leading) {
                  null => SizedBox(width: style.iconSize ?? widget.style.tree.iconSize ?? 24),
                  IconData icon => Icon(icon),
                  final leading => Div(child: leading),
                },
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        label: widget.builder == null
            ? _label(node)
            : Builder(
                builder: (context) {
                  final custom = widget.builder!(context, node);
                  return custom == null ? _label(node) : ExcludeFocus(excluding: node.disabled, child: custom);
                },
              ),
      ),
    );
  }

  // 溢出策略是盒自身的排版配置，不从外层 Div 继承。复用单行样式，避免每个节点另建 Style。
  static final _labelStyles = {
    for (final overflow in TextOverflow.values) overflow: Style(softWrap: false, maxLines: 1, textOverflow: overflow),
  };

  /// 只隐藏和行语义重复的标签；自定义编辑器仍在行样式作用域内构建。
  Widget _label(TreeItem node) {
    final preview = _preview == node.value;
    final child = Div(
      key: preview ? _labelKey : null,
      style:
          _labelStyles[widget.style.row.textOverflow ?? widget.style.tree.textOverflow] ??
          const Style(softWrap: false, maxLines: 1),
      child: node.label ?? '',
    );
    return ExcludeSemantics(
      excluding: node.semanticLabel != null || node.label is String || node.label is num,
      child: preview ? widget.labelTooltip!(_popupKey, node.label as String, child) : child,
    );
  }
}

/// 与行根节点的 ValueKey 区分；行挪动时仍按稳定业务值复用编辑器、动画等状态。
class _SlotKey extends ValueKey<Object> {
  const _SlotKey(super.value);
}

/// 单选只影响旧行和新行；离屏行不保存监听器，再次挂载时直接读取当前值。
class _TreeSelection extends InheritedModel<Object> {
  const _TreeSelection({required this.selected, required this.preview, required super.child});

  final Object? selected, preview;

  @override
  bool updateShouldNotify(_TreeSelection oldWidget) => oldWidget.selected != selected || oldWidget.preview != preview;

  @override
  bool updateShouldNotifyDependent(_TreeSelection oldWidget, Set<Object> dependencies) =>
      selected != oldWidget.selected &&
          (dependencies.contains(selected) || dependencies.contains(oldWidget.selected)) ||
      preview != oldWidget.preview && (dependencies.contains(preview) || dependencies.contains(oldWidget.preview));
}
