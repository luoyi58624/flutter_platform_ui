part of 'table.dart';

/// 实例图标优先；内置矢量标记跟随 TableStyle 的图标尺寸和颜色，不参与正文排版。
extension on TableState {
  /// 排序表头允许点击冒泡，行内按钮独占点击。
  Event _tableCellEvent(VoidCallback activate, {bool stopRowTap = true}) => .new(
    config: const .new(keyboardActivation: .button),
    onTap: (event) {
      if (stopRowTap) event.stopPropagation();
      if (!event.defaultPrevented) activate();
    },
  );

  /// 行选择框与表头全选框。
  Widget _tableCheckbox({
    required String? label,
    required bool checked,
    required bool indeterminate,
    required bool disabled,
    required VoidCallback onPressed,
  }) {
    return Div(
      // 在平台装饰之外截断行点击。空格由复选框处理，选择列只补充 Enter 首按。
      event: .new(
        behavior: .deferToChild,
        onTapDown: (event) => event.stopPropagation(),
        onKeyDown: (event) {
          if (disabled || event.defaultPrevented) return;
          if (event.logicalKey != .enter && event.logicalKey != .numpadEnter) return;
          event
            ..preventDefault()
            ..stopPropagation();
          onPressed();
        },
      ),
      semantics: .new(container: true, mergeDescendants: true, label: label),
      child: Checkbox<bool>.toggle(
        // 控制器每次重建都提供最新快照。同帧撤销时布尔值未变，也要覆盖控件的本地切换。
        modelValue: .new(checked),
        indeterminate: indeterminate,
        disabled: disabled,
        onChanged: disabled ? null : (_) => onPressed(),
        style: _checkboxStyle ??= checkboxStyle,
        builder: checkboxBuilder,
      ),
    );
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
        child: icons.expand,
      ),
    );
    return StopPropagation(child: buildExpandButton(button));
  }

  /// 标题和箭头组成一个整体。数值列从尾部对齐时将箭头移到标题前面，避免遮住数字。
  Object _sortableContent(Object content, TextAlign? align, bool? ascending) {
    final mark = switch (ascending) {
      true => icons.ascending,
      false => icons.descending,
      null => unsortedIcon,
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
        final trailing = TableState._alignmentOf(align).resolve(direction).x > 0;
        return Row(
          mainAxisSize: .min,
          textDirection: trailing ? .rtl : .ltr,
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
