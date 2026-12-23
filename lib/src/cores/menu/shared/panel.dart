part of '../menu.dart';

typedef _Activate = void Function({bool enter});

/// 每个面板只持有一种交互实现。命令、焦点和分支归 Menu 管理，平台只决定输入和呈现方式。
abstract class _MenuInteraction {
  _MenuInteraction(this.menu);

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
  Event rowEvent(int index, BuildContext? anchor, _Activate activate);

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
      child: child,
    ),
  );

  /// 两端使用同一列和滚动布局。触屏可把面板上、下留白并入首尾命中区。
  Widget list(_MenuRows rows, {ScrollController? controller, double top = 0, double bottom = 0}) {
    final items = widget.items;
    Widget buildRow(int index) {
      final item = items[index];
      final before = index == 0 ? top : 0.0;
      final after = index == items.length - 1 ? bottom : 0.0;
      if (item.isDivider) {
        // 分割线不需要扩大命中区，面板留白不能加在线条的背景上。
        final line = Divider.line(style: widget.style.dividerStyle);
        if (before == 0 && after == 0) return line;
        return Padding(
          padding: EdgeInsets.only(top: before, bottom: after),
          child: line,
        );
      }
      return buildItem(index, _extendEdge(rows.itemStyle, before, after), rows.build(context, item));
    }

    return Scroll.sliver(
      controller: controller,
      shrinkWrap: true,
      primary: false,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [for (var i = 0; i < items.length; i++) buildRow(i)],
          ),
        ),
      ],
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
    final expanded = open?.index == index;
    Widget build([BuildContext? anchor]) {
      void activate({bool enter = true}) {
        if (item.disabled || Popup.maybeOf(context)?.isOpen == false) return;
        if (anchor == null) {
          menu._invoke(item);
        } else {
          cancelPending();
          menu._show(index, anchor, enter: enter, onOpen: onOpen);
        }
      }

      return Div(
        disabled: item.disabled,
        autofocus: widget.autofocus && item.autofocus && !item.disabled,
        selected: expanded && highlight,
        style: style,
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          role: SemanticsRole.menuItem,
          enabled: !item.disabled,
          expanded: branch ? expanded : null,
          onTap: item.disabled ? null : activate,
        ),
        event: item.disabled ? null : rowEvent(index, anchor, activate),
        child: content,
      );
    }

    return branch && !item.disabled ? Builder(builder: build) : build();
  }
}
