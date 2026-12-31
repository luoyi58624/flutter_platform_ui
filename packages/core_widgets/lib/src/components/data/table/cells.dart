part of 'table.dart';

/// 实例图标优先；内置矢量标记跟随 TableStyle 的图标尺寸和颜色，不参与正文排版。
extension on _TableViewState {
  /// 保留表格的 Enter / 空格策略并截断行点击，切换和半选语义交给 Checkbox。
  static final _selectionEvent = Event(
    config: const EventConfig(keyboardActivation: .button),
    onTap: (event) => event.stopPropagation(),
  );

  /// 排序表头允许点击冒泡，行内按钮独占点击。
  Event _tableCellEvent(VoidCallback activate, {bool stopRowTap = true}) => Event(
    config: const EventConfig(keyboardActivation: .button),
    onTap: (event) {
      if (stopRowTap) event.stopPropagation();
      if (!event.defaultPrevented) activate();
    },
  );

  /// 行选择框与表头全选框。
  Widget _tableCheckbox(
    TableStyle style, {
    required String? label,
    required bool checked,
    required bool indeterminate,
    required bool disabled,
    required VoidCallback onPressed,
  }) {
    final icons = widget.icons;
    final checkbox = Checkbox.toggle(
      grouped: true,
      value: checked,
      indeterminate: indeterminate,
      disabled: disabled,
      semanticLabel: label,
      event: _selectionEvent,
      onChanged: disabled ? null : (_) => onPressed(),
      style: _checkboxStyle ??= widget.style._checkboxHitStyle,
      builder: (_, state) => Div(
        style: style._selectionStyle(state),
        child: switch (state) {
          false => null,
          null => icons?.remove ?? Components.instance.icons.remove,
          true => icons?.check ?? Components.instance.icons.check,
        },
      ),
    );
    // 在控件及其装饰之外截断按压，防止行也响应。
    return StopPropagation(child: widget.checkboxBuilder?.call(checkbox) ?? checkbox);
  }

  /// 展开列的箭头按钮。
  Widget _tableExpandArrow(
    BuildContext context,
    Style style, {
    required String? label,
    required bool expanded,
    required bool disabled,
    required VoidCallback onPressed,
  }) {
    final activation = Button.wrapEvent(event: disabled ? null : _tableCellEvent(onPressed));
    final button = Div(
      disabled: disabled,
      event: activation,
      semantics: Button.wrapSemantics(disabled: disabled, label: label, onTap: activation?.onTap),
      style: const Style(alignment: .center, widthFactor: 1, heightFactor: 1).merge(style),
      child: Div(
        style: style._expandIconStyle(context, expanded),
        semantics: .new(expanded: expanded),
        child: widget.icons?.expand ?? Components.instance.icons.tableExpand,
      ),
    );
    return StopPropagation(child: widget.expandButtonBuilder?.call(button) ?? button);
  }

  /// 标题和箭头组成一个整体。数值列从尾部对齐时将箭头移到标题前面，避免遮住数字。
  Object _sortableContent(TableStyle style, Object content, TextAlign? align, bool? ascending) {
    final mark = switch (ascending) {
      true => widget.icons?.ascending ?? Components.instance.icons.sortAscending,
      false => widget.icons?.descending ?? Components.instance.icons.sortDescending,
      null => widget.unsortedIcon,
    };
    if (mark == null) return content;
    final title = content is Widget ? content : Div(child: content);
    final icon = style._sortIconStyle(sorted: ascending != null);
    final width = icon.width is num ? (icon.width as num).toDouble() : 20.0;
    final indicator = ExcludeSemantics(
      child: Div(style: icon, child: mark),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // 拖窄时优先保留标题，不能让箭头挤出列边界。
        if (constraints.maxWidth < width + 12) return title;
        final direction = Directionality.of(context);
        final trailing = _TableViewState._alignmentOf(align).resolve(direction).x > 0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: trailing ? TextDirection.rtl : TextDirection.ltr,
          spacing: 4,
          children: [
            Flexible(child: title),
            indicator,
          ],
        );
      },
    );
  }
}
