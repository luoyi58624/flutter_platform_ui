part of 'tabs.dart';

/// 文档式页签栏：按可用宽度均分，标题溢出后滚动，支持中键关闭和同栏拖动排序。
///
/// 与 [WinTabs] 使用相同的 [base.TabItem]、键盘导航和正文保活规则。
/// 列表、选中项和关闭确认由调用者控制；不提供回调时隐藏对应按钮或禁用重排。
class const WinDocumentTabs<T extends Object>({
  super.key,
  required final List<base.TabItem<T>> tabs,
  final T? value,
  final ValueChanged<T>? onChanged,
  final VoidCallback? onAdd,
  final ValueChanged<T>? onClose,

  /// 第二个参数是移动后的最终索引。仅接受本栏内的来源，不跨窗口传送内容。
  final void Function(T value, int index)? onReorder,
  final bool keepAlive = true,
  final bool autofocus = false,
  final String addLabel = '新建标签页',
}) extends StatefulWidget {
  @override
  State<WinDocumentTabs<T>> createState() => _DocumentTabs<T>();
}

typedef _TabMove<T extends Object> = ({_DocumentTabs<T> owner, T value});

class _DocumentTabs<T extends Object> extends State<WinDocumentTabs<T>> {
  static const _maximum = 235.0;
  static const _addWidth = 38.0;
  late ControlSkin skin;
  late double height;
  String _label(base.TabItem<T> item, int index) =>
      item.semanticLabel ?? (item.label is String ? item.label as String : '标签页 ${index + 1}');
  Color get face => Color(skin.dark ? 0xff202020 : 0xffdee1e6);

  @override
  Widget build(BuildContext context) {
    skin = ControlSkin.of(context);
    height = math.max(34.0, MediaQuery.textScalerOf(context).scale(13) * 1.3 + 10);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final closing = widget.onClose != null;
    final tabs = base.Tabs<T>(
      tabs: widget.tabs,
      value: widget.value,
      onChanged: (v) {
        if (v != null) widget.onChanged?.call(v);
      },
      keepAlive: widget.keepAlive,
      autofocus: widget.autofocus,
      minTabWidth: 112,
      maxTabWidth: _maximum,
      minTabHeight: height,
      stripBuilder: _strip,
      tabStyleBuilder: (context, tab) => core.Style(
        height: height,
        alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
        padding: EdgeInsets.only(left: rtl && closing ? 30 : 11, right: !rtl && closing ? 30 : 11),
        bgColor: tab.selected ? skin.paper : face,
        color: skin.ink,
        fontSize: 13,
        lineHeight: 1.28,
        maxLines: 1,
        textOverflow: .ellipsis,
        cursor: SystemMouseCursors.basic,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        border: tab.selected && skin.contrast ? core.Border.all(borderColor: skin.ink) : null,
        onHover: tab.selected ? null : core.Style(bgColor: Color(skin.dark ? 0xff383838 : 0xffeef1f5)),
        onDisabled: const core.Style(opacity: .44),
        onFocusVisible: core.Style(outline: skin.focus.outline?.copyWith(outlineOffset: -3)),
      ),
      tabBuilder: (context, tab, row) {
        final item = tab.item;
        final label = _label(item, tab.index);
        final movable = !item.disabled && widget.onReorder != null;
        Widget button = WinTooltip(message: label, child: row);
        if (movable) button = _drag(item.value, label, button);
        if (closing && !item.disabled) {
          button = Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (e.buttons == kMiddleMouseButton) widget.onClose?.call(item.value);
            },
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                button,
                PositionedDirectional(
                  end: 4,
                  top: (height - 22) / 2,
                  child: WinCommandButton(
                    width: 22,
                    height: 22,
                    tooltip: '关闭标签页',
                    semanticLabel: '关闭 $label',
                    onPressed: () => widget.onClose?.call(item.value),
                    child: WinIcon(.close, size: 11, color: skin.ink),
                  ),
                ),
              ],
            ),
          );
        }
        // tabBar 只能直接包含 tab；把右侧关闭按钮合并为同一页签的辅助动作，
        // 复用基础控件的激活回调，读屏不会把按钮当成第二个标签。
        return Semantics(
          role: .tab,
          container: true,
          excludeSemantics: true,
          enabled: !item.disabled,
          selected: tab.selected,
          label: label,
          focusable: !item.disabled,
          focused: row.focusNode?.hasFocus,
          onTap: item.disabled ? null : row.semantics?.properties.onTap,
          customSemanticsActions: closing && !item.disabled
              ? {const CustomSemanticsAction(label: '关闭标签页'): () => widget.onClose?.call(item.value)}
              : null,
          child: button,
        );
      },
    );
    // 仅显示栏时保留可拖动的标题空白，有正文则与窗口同宽。
    if (widget.tabs.any((t) => t.child != null)) return tabs;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widget.tabs.length * _maximum + (widget.onAdd == null ? 0 : _addWidth)),
      child: tabs,
    );
  }

  Widget _strip(BuildContext context, Widget strip) => ColoredBox(
    color: face,
    child: LayoutBuilder(
      builder: (context, box) {
        final add = widget.onAdd == null || box.maxWidth < 100 && widget.tabs.isNotEmpty
            ? 0.0
            : math.min(_addWidth, box.maxWidth);
        final width = math.min(box.maxWidth - add, widget.tabs.length * _maximum);
        final compact = widget.tabs.isNotEmpty && width < (widget.tabs.length > 1 ? 158 : 112);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: width,
              height: height,
              child: compact
                  ? _picker(context, width, add == 0)
                  : _OverflowStrip(strip: strip, height: height, flat: true),
            ),
            if (add > 0)
              WinCommandButton(
                width: add,
                height: height,
                tooltip: widget.addLabel,
                onPressed: widget.onAdd,
                child: WinIcon(.add, size: 15, color: skin.ink),
              ),
          ],
        );
      },
    ),
  );

  /// 标题栏只剩一小段空间时不把半个页签挤在两个滚动按钮之间。
  /// 摘要菜单仍写回同一个 TabsState，切换宽度不会重建正文或丢失未受控选择。
  Widget _picker(BuildContext context, double width, bool includeAdd) {
    final owner = context.findAncestorStateOfType<base.TabsState<T>>()!;
    final items = widget.tabs;
    final index = items.indexWhere((item) => item.value == owner.effectiveValue);
    final current = index < 0 ? null : items[index];
    final title = current == null ? '标签页' : _label(current, index);
    return WinMenuButton(
      width: width,
      height: height,
      chevron: width >= 65,
      tooltip: '选择标签页',
      semanticLabel: title,
      style: core.Style(bgColor: skin.paper, padding: width >= 65 ? const EdgeInsets.symmetric(horizontal: 6) : null),
      items: [
        for (final (i, item) in items.indexed)
          MenuItem(
            title: _label(item, i),
            selected: index == i,
            disabled: item.disabled,
            onPressed: () {
              if (owner.mounted) owner.setValue(item.value);
            },
          ),
        if (includeAdd && widget.onAdd != null) MenuItem(title: widget.addLabel, onPressed: widget.onAdd),
        if (current != null && widget.onClose != null)
          MenuItem(title: '关闭当前标签页', disabled: current.disabled, onPressed: () => widget.onClose?.call(current.value)),
      ],
      child: width < 65
          ? const WinIcon(.list)
          : Text(
              title,
              style: TextStyle(fontSize: 13, color: skin.ink),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
    );
  }

  /// 拖动反馈只绘制纯标题，不把包含 GlobalKey 的自定义标签挂载第二次。
  Widget _drag(T value, String label, Widget row) => DragTarget<_TabMove<T>>(
    onWillAcceptWithDetails: (event) => event.data.owner == this && event.data.value != value,
    onAcceptWithDetails: (event) {
      final index = widget.tabs.indexWhere((item) => item.value == value);
      if (index < 0 || !widget.tabs.any((item) => item.value == event.data.value && !item.disabled)) return;
      widget.onReorder?.call(event.data.value, index);
    },
    builder: (context, moves, _) => DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: moves.isEmpty ? null : Border(bottom: BorderSide(color: skin.accent, width: 3)),
      ),
      child: Draggable<_TabMove<T>>(
        data: (owner: this, value: value),
        maxSimultaneousDrags: 1,
        axis: Axis.horizontal,
        childWhenDragging: Opacity(opacity: .35, child: row),
        feedback: Container(
          width: 164,
          height: height,
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: skin.paper,
            border: Border.all(color: skin.accent),
            boxShadow: const [BoxShadow(color: Color(0x30000000), blurRadius: 8)],
          ),
          child: Text(
            label,
            style: TextStyle(color: skin.ink, fontSize: 13, decoration: TextDecoration.none),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        child: row,
      ),
    ),
  );
}
