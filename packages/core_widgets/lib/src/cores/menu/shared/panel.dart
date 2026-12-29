part of '../menu.dart';

/// 非空时在挂载后按本次输入来源进入子面板；悬停展开不转移焦点。
typedef _Activate = void Function({FocusReason? enter});

/// 键盘展开与行点击共用平台的激活入口，触屏返回式菜单也会走原有的过渡。
class _MenuAnchor {
  final key = GlobalKey();
  late _Activate activate;
}

/// 每个面板只持有一种交互实现。命令、焦点和分支归 Menu 管理，平台只决定输入和呈现方式。
abstract class _MenuInteraction {
  _MenuInteraction(this.menu);

  static const _line = Style(width: '100%', height: 1, bgColor: Color(0x33000000));

  final _MenuState menu;
  Menu get widget => menu.widget;
  BuildContext get context => menu.context;
  _Branch? get open => menu._open;
  MenuItem? get openedItem => open == null ? null : widget.items[open!.index];

  /// 取消尚未完成的交互，例如桌面悬停计时。不会销毁仍在退场的面板。
  void cancelPending() {}

  /// 键盘接管导航时停止悬停，不撤销已失焦分支的收起计时。
  void cancelHover() {}

  void dispose();

  Widget buildPanel();
  Widget buildSubmenu(Widget panel, Object group);
  Widget buildItem(int index, Style style, Widget content);
  Event rowEvent(int index, bool branch, _Activate activate);

  // 只给可展开的行绑定稳定的键。品牌可在 Div 外包裹任意布局或绘制节点。
  final _anchors = <int, _MenuAnchor>{};

  /// 悬停计时器和语义点击都可能晚于行卸载，应在激活时再取实际行的节点。
  DivElement? _anchor(int index) {
    final item = _anchors[index]?.key.currentContext;
    return item is DivElement && item.renderObject.attached ? item : null;
  }

  /// 品牌默认、面板共享和实例三层依次合并；不让装饰器重新定义盒模型。
  Style? _itemStyle(MenuItem item, Style? shared, BuildContext source, {Style? fallback}) {
    final builder = widget.itemStyleBuilder;
    final preset = builder?.call(source, item);
    final base = preset?.merge(shared) ?? shared ?? fallback;
    return base?.merge(item.style) ?? item.style;
  }

  Widget _decorate(MenuItem item, Div row) => widget.itemBuilder?.call(context, item, row) ?? row;

  bool _acceptsHover(PointerEventDetails event) =>
      !event.defaultPrevented && (widget.hoverIntent.devices?.contains(event.pointerEvent.kind) ?? true);

  /// 行标题、快捷键和图标的测量始终在同一层面板内完成。
  Widget panel(Widget child, {Style? style, Event? event, bool fillWidth = false}) => Div(
    semantics: Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.menu),
    style: style,
    event: event,
    child: _MenuLayout(
      fillWidth: fillWidth || Dimension.parse(style?.width) != null,
      minShortcutWidth: widget.style.minShortcutWidth ?? 0,
      pixelRatio: style?.options?.pixelSnap == true ? MediaQuery.maybeDevicePixelRatioOf(context) ?? 1 : 1,
      child: child,
    ),
  );

  /// 两端使用同一列和滚动布局。触屏可把面板上、下留白并入首尾命中区。
  Widget list(_MenuRows rows, {GlobalKey<ScrollState>? scrollKey, double top = 0, double bottom = 0}) {
    final items = widget.items;
    Widget buildRow(BuildContext context, int index) {
      final item = items[index];
      final before = index == 0 ? top : 0.0;
      final after = index == items.length - 1 ? bottom : 0.0;
      if (item.isDivider) {
        // 分割线不需要扩大命中区，面板留白不能加在线条的背景上。
        final line = Div(style: _line.merge(_itemStyle(item, widget.style.dividerStyle, context)));
        if (before == 0 && after == 0) return line;
        return Padding(
          padding: EdgeInsets.only(top: before, bottom: after),
          child: line,
        );
      }
      if (item.isGroup) {
        final style = _extendEdge(_itemStyle(item, widget.style.groupStyle, context) ?? const Style(), before, after);
        return Div(
          semantics: Semantics(header: true),
          style: style,
          child: _MenuCell(
            fixed: (style.padding?.horizontal ?? 0) + (style.margin?.horizontal ?? 0),
            child: Text(item.title),
          ),
        );
      }
      final style = _itemStyle(item, widget.style.itemStyle, context, fallback: rows.fallbackItemStyle)!;
      final title = widget.itemTitleBuilder?.call(item) ?? item.title;
      return buildItem(index, _extendEdge(style, before, after), rows.build(context, item, style, title));
    }

    // 等面板 Div 提供配色和局部变量后再解析行，不能读取面板外的页面样式。
    return Builder(
      builder: (context) => Scroll(
        key: scrollKey,
        keepOffset: scrollKey == null,
        builder: scrollKey == null
            ? null
            : (context, viewport) => CustomPaint(
                foregroundPainter: _Thumb(
                  Scroll.of(context),
                  ThemeModeProvider.isDark(context),
                  Directionality.of(context) == .rtl,
                ),
                child: viewport,
              ),
        primary: false,
        children: [
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [for (var i = 0; i < items.length; i++) buildRow(context, i)],
          ),
        ],
      ),
    );
  }

  /// 把面板留白计入首尾行的命中区域和固定尺寸，保留百分比等相对尺寸的声明。
  static Style _extendEdge(Style style, double top, double bottom) {
    if (top == 0 && bottom == 0) return style;
    final inset = EdgeInsets.only(top: top, bottom: bottom);
    Object? extend(Object? length) => length is num ? length + inset.vertical : length;
    return style.copyWith(
      padding: style.padding?.add(inset) ?? inset,
      minHeight: extend(style.minHeight),
      height: extend(style.height),
    );
  }

  /// 点击、键盘和辅助功能共用同一个激活入口。只给可用分支创建定位锚点。
  Widget row(
    int index,
    Style style,
    Widget content, {
    bool highlight = true,
    void Function(_Branch, Animation<double>)? onOpen,
  }) {
    final item = widget.items[index];
    final branch = item.children.isNotEmpty;
    final check = item.showsCheck(widget.style);
    final expanded = open?.index == index;
    void activate({FocusReason? enter = FocusReason.programmatic}) {
      if (item.disabled || !menu.mounted || Popup.maybeOf(context)?.isOpen == false) return;
      if (!branch) {
        menu._invoke(item);
      } else {
        cancelPending();
        menu._show(index, enter: enter, onOpen: onOpen);
      }
    }

    final anchor = branch && !item.disabled ? _anchors.putIfAbsent(index, _MenuAnchor.new) : null;
    anchor?.activate = activate;
    return _decorate(
      item,
      Div(
        key: anchor?.key,
        disabled: item.disabled,
        autofocus: widget.autofocus && item.autofocus && !item.disabled,
        selected: item.selected || expanded && highlight,
        style: style,
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          role: check ? .menuItemCheckbox : .menuItem,
          enabled: !item.disabled,
          expanded: branch ? expanded : null,
          checked: check ? item.selected : null,
          selected: !check && item.selected ? true : null,
          onTap: item.disabled ? null : activate,
        ),
        event: item.disabled ? null : rowEvent(index, branch, activate),
        child: content,
      ),
    );
  }
}
