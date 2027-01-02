part of 'index.dart';

/// 文档式页签栏：按可用宽度均分，标题溢出后滚动，支持中键关闭和同栏拖动排序。
///
/// 与 [base.Tabs] 使用相同的 [base.TabItem]、键盘导航和正文保活规则。
/// 列表、选中项和关闭确认由调用者控制；不提供回调时隐藏对应按钮或禁用重排。
class const WinDocumentTabs<T extends Object>({
  super.key,
  required super.tabs,
  super.value,
  super.onChanged,
  final VoidCallback? onAdd,
  final ValueChanged<T>? onClose,

  /// 第二个参数是移动后的最终索引。仅接受本栏内的来源，不跨窗口传送内容。
  final void Function(T value, int index)? onReorder,
  super.keepAlive,
  super.autofocus,
  final String addLabel = '新建标签页',
}) extends base.Tabs<T> {
  @override
  base.TabsState<T> createState() => _DocumentTabs<T>();
}

typedef _TabMove<T extends Object> = ({_DocumentTabs<T> owner, T value});

class _DocumentTabs<T extends Object> extends base.TabsState<T> {
  @override
  WinDocumentTabs<T> get widget => super.widget as WinDocumentTabs<T>;

  // 浮层、拖放和读屏回调都可能迟于列表更新，按业务值复核，不复用旧下标。
  int _enabledIndex(T id) => mounted ? widget.tabs.indexWhere((t) => t.value == id && !t.disabled) : -1;

  void _close(T id) {
    if (_enabledIndex(id) >= 0) widget.onClose?.call(id);
  }

  static const _maximum = 235.0;
  static const _addWidth = 38.0;
  late ControlSkin skin;
  late double height;
  String _label(base.TabItem<T> item, int index) =>
      item.semanticLabel ?? (item.label is String ? item.label as String : '标签页 ${index + 1}');
  Color get face => .new(skin.dark ? 0xff202020 : 0xffdee1e6);

  @override
  core.Style buildDefaultStyle() {
    skin = .of(context);
    height = math.max(34.0, MediaQuery.textScalerOf(context).scale(13) * 1.3 + 10);
    final rtl = Directionality.of(context) == .rtl;
    final closing = widget.onClose != null;
    return .new(
      minWidth: 112,
      maxWidth: _maximum,
      minHeight: height,
      height: height,
      alignment: rtl ? .centerRight : .centerLeft,
      padding: .only(left: rtl && closing ? 30 : 11, right: !rtl && closing ? 30 : 11),
      color: skin.ink,
      fontSize: 13,
      lineHeight: 1.28,
      maxLines: 1,
      textOverflow: .ellipsis,
      cursor: SystemMouseCursors.basic,
      borderRadius: const .vertical(top: .circular(6)),
      onDisabled: const .new(opacity: .44),
      onFocusVisible: .new(outline: skin.focus.outline?.copyWith(outlineOffset: -3)),
    );
  }

  @override
  core.Style buildTabStyle(BuildContext context, base.TabItemState<T> tab) => .new(
    bgColor: tab.selected ? skin.paper : face,
    border: tab.selected && skin.contrast ? .all(borderColor: skin.ink) : null,
    onHover: tab.selected ? null : .new(bgColor: .new(skin.dark ? 0xff383838 : 0xffeef1f5)),
  );

  @override
  Widget buildTab(BuildContext context, base.TabItemState<T> tab, Div row) {
    final item = tab.item;
    final closing = widget.onClose != null && !item.disabled;
    void close() => _close(item.value);
    final label = _label(item, tab.index);
    Widget button = base.Tooltip(message: label, child: row);
    if (!item.disabled && widget.onReorder != null) button = _drag(item.value, label, button);
    if (closing) {
      button = Div(
        event: .new(
          onPointerDown: (e) {
            if (e.buttons == kMiddleMouseButton) close();
          },
        ),
        child: Stack(
          fit: .passthrough,
          children: [
            button,
            PositionedDirectional(
              end: 4,
              top: (height - 22) / 2,
              child: WinCommandButton(
                style: const .new(width: 22, height: 22),
                tooltip: '关闭标签页',
                semanticLabel: '关闭 $label',
                onPressed: close,
                child: WinIcon(.close, size: 11, color: skin.ink),
              ),
            ),
          ],
        ),
      );
    }
    // tabBar 只能直接包含 tab；把右侧关闭按钮合并为同一页签的辅助动作，
    // 复用基础控件的激活回调，读屏不会把按钮当成第二个标签。
    return Div(
      semantics: .new(
        container: true,
        properties: .new(
          role: .tab,
          enabled: !item.disabled,
          selected: tab.selected,
          label: label,
          focused: item.disabled ? null : row.focusNode?.hasFocus,
          onTap: row.semantics?.properties.onTap,
          customSemanticsActions: closing ? {const .new(label: '关闭标签页'): close} : null,
        ),
      ),
      child: ExcludeSemantics(child: button),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = super.build(context);
    // 仅显示栏时保留可拖动的标题空白，有正文则与窗口同宽。
    if (widget.tabs.any((t) => t.child != null)) return tabs;
    return Div(
      style: .new(maxWidth: widget.tabs.length * _maximum + (widget.onAdd == null ? 0 : _addWidth)),
      child: tabs,
    );
  }

  @override
  Widget buildStrip(BuildContext context, Widget strip) => Div(
    style: .new(bgColor: face),
    child: LayoutBuilder(
      builder: (context, box) {
        final add = widget.onAdd == null || box.maxWidth < 100 && widget.tabs.isNotEmpty
            ? 0.0
            : math.min(_addWidth, box.maxWidth);
        final width = math.min(box.maxWidth - add, widget.tabs.length * _maximum);
        final compact = widget.tabs.isNotEmpty && width < (widget.tabs.length > 1 ? 158 : 112);
        return Row(
          mainAxisSize: .min,
          crossAxisAlignment: .end,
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
                style: .new(width: add, height: height),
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
    final items = widget.tabs;
    final index = items.indexWhere((item) => item.value == effectiveValue);
    final current = index < 0 ? null : items[index];
    final title = current == null ? '标签页' : _label(current, index);
    return WinMenuButton(
      chevron: width >= 65,
      tooltip: '选择标签页',
      semanticLabel: title,
      style: .new(
        width: width,
        height: height,
        bgColor: skin.paper,
        padding: width >= 65 ? const .symmetric(horizontal: 6) : null,
      ),
      items: [
        for (final (i, item) in items.indexed)
          MenuItem(
            title: _label(item, i),
            selected: index == i,
            disabled: item.disabled,
            onPressed: () {
              if (_enabledIndex(item.value) >= 0) setValue(item.value);
            },
          ),
        if (includeAdd && widget.onAdd != null) MenuItem(title: widget.addLabel, onPressed: widget.onAdd),
        if (current != null && widget.onClose != null)
          MenuItem(
            title: '关闭当前标签页',
            disabled: current.disabled,
            onPressed: () {
              if (mounted && effectiveValue == current.value) _close(current.value);
            },
          ),
      ],
      child: width < 65
          ? const WinIcon(.list)
          : Text(
              title,
              style: .new(fontSize: 13, color: skin.ink, maxLines: 1, textOverflow: .ellipsis),
            ),
    );
  }

  /// 拖动反馈只绘制纯标题，不把包含 GlobalKey 的自定义标签挂载第二次。
  Widget _drag(T value, String label, Widget row) => DragTarget<_TabMove<T>>(
    onWillAcceptWithDetails: (event) => event.data.owner == this && event.data.value != value,
    onAcceptWithDetails: (event) {
      final index = _enabledIndex(value);
      if (index < 0 || _enabledIndex(event.data.value) < 0) return;
      widget.onReorder?.call(event.data.value, index);
    },
    builder: (context, moves, _) => Div(
      style: .new(
        border: moves.isEmpty ? null : .only(borderBottom: .new(borderColor: skin.accent, borderWidth: 3)),
      ),
      child: WinDraggable<_TabMove<T>>(
        data: (owner: this, value: value),
        supportedDevices: null,
        axis: .horizontal,
        childWhenDragging: Div(style: .new(opacity: .35), child: row),
        feedback: Div(
          style: .new(
            width: 164,
            height: height,
            alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
            padding: const .symmetric(horizontal: 10),
            bgColor: skin.paper,
            border: .all(borderColor: skin.accent),
            boxShadow: const [.new(color: .new(0x30000000), blurRadius: 8)],
          ),
          child: Text(
            label,
            style: .new(color: skin.ink, fontSize: 13, textDecorationLine: .none, maxLines: 1, textOverflow: .ellipsis),
          ),
        ),
        child: row,
      ),
    ),
  );
}
