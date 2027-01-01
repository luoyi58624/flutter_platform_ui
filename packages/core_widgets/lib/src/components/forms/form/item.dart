part of 'form.dart';

/// [Tokens.formItem]：表单项的标签、错误提示与布局密度。
@immutable
class const FormItemThemeData({
  /// 整体样式，底部外边距可用于预留错误槽。
  final Style? style,

  /// 标签样式。
  final Style? labelStyle,

  /// 错误样式，颜色同时用于必填标记。
  final Style? errorStyle,

  /// 使用紧凑布局。
  final bool? compact,
}) implements ElMergeModel<FormItemThemeData> {
  @override
  FormItemThemeData merge(FormItemThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          labelStyle: labelStyle?.merge(other.labelStyle) ?? other.labelStyle,
          errorStyle: errorStyle?.merge(other.errorStyle) ?? other.errorStyle,
          compact: other.compact ?? compact,
        );
}

/// 将控件绑定到表单字段；不在 [Form] 内时仍可显示标签和外部错误。
class const FormItem({
  super.key,

  /// 对应 [Form.model] 的字段名。省略时子控件不接管表单值。
  final String? prop,
  final String? label,
  final double? labelWidth,
  final FormLabelPosition? labelPosition,

  /// 只控制必填标记，省略时从字段规则推导。
  final bool? required,

  /// 非 null 时优先于表单校验结果，空串隐藏错误。
  final String? error,

  /// 为长错误自动增高。开启后底部间距作为错误槽的最小高度，默认实现用浮层，移动端会为长错误增高。
  final bool? growForError,

  /// 表单项整体样式，可通过下边距为错误提示留出空间。
  final Style? style,

  /// 标签样式，显式设置的宽度和对齐方式优先于标签布局配置。
  final Style? labelStyle,

  /// 错误提示样式。必填标记只复用其颜色。
  final Style? errorStyle,
  required final Widget child,
}) extends StatefulWidget {
  /// 查找最近的表单项。控件在 initState 中首次绑定时传 listen: false。
  static FormItem? maybeOf(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<_FormItemScope>()
        : context.getInheritedWidgetOfExactType<_FormItemScope>();
    return scope?.item;
  }

  @override
  // ignore: no_logic_in_create_state
  FormItemState createState() => Components.instance.createFormItemState();
}

/// 表单项只有一份字段作用域，标签、错误定位和读屏提示均由这里维护。
class FormItemState extends State<FormItem> {
  // 退场期间保留上一条消息，动画中途出现新错误时直接切换。
  String? _lastError;

  /// 当前表单项的主题。只在构建时解析一次。
  @protected
  FormItemThemeData get themeData => _themeData;
  late FormItemThemeData _themeData;

  /// 平台在实例和主题未指定的字段上补默认值。
  @protected
  @mustCallSuper
  FormItemThemeData buildDefaultStyle(FormLabelPosition position) =>
      themeData.merge(.new(style: widget.style, labelStyle: widget.labelStyle, errorStyle: widget.errorStyle));

  @override
  Widget build(BuildContext context) => buildFormItem(context);

  /// 平台可以按可用宽度调整标签位置，不再创建第二个 FormItem。
  @protected
  Widget buildFormItem(
    BuildContext context, {
    FormLabelPosition? position,
    double? labelWidth,
    bool growForError = true,
  }) {
    final form = Form.configurationOf(context)?.widget;
    position ??= widget.labelPosition ?? form?.labelPosition ?? .right;
    final grow = widget.growForError ?? growForError;
    _themeData = StyleContext(context).getVar<FormItemThemeData>(Tokens.formItem) ?? const .new();
    final appearance = buildDefaultStyle(position);
    final style = appearance.style;
    final errorStyle = appearance.errorStyle!;
    final prop = widget.prop;
    final error =
        widget.error ?? (prop == null ? null : Form.maybeOf(context, listen: true, prop: prop)?.errorMessages[prop]);
    final horizontal = widget.label != null && position != .top;
    final label = appearance.labelStyle!;
    // 标签宽度与摆放方向属于表单布局，不从其他外观补色或补间距。
    final labelStyle = label.copyWith(
      width: label.width ?? (horizontal ? widget.labelWidth ?? form?.labelWidth ?? labelWidth : null),
      heightFactor: label.heightFactor ?? 1,
      alignment: label.alignment ?? (position == .right ? Alignment.centerRight : Alignment.centerLeft),
    );
    final required = widget.required ?? (prop != null && form?.rules?[prop]?.any((r) => r is RequiredFormRule) == true);
    final row = Flex(
      direction: horizontal ? .horizontal : .vertical,
      mainAxisSize: .min,
      crossAxisAlignment: horizontal ? .center : .stretch,
      children: [
        if (widget.label case final label?)
          Div(
            style: labelStyle,
            child: Row(
              mainAxisSize: .min,
              children: [
                if (required)
                  Div(
                    style: .new(color: errorStyle.color),
                    child: '*',
                  ),
                Flexible(child: Div(child: '$label${form?.labelSuffix ?? ''}')),
              ],
            ),
          ),
        // 切换标签方向不替换控件子树，保留焦点和字段注册。
        Expanded(
          flex: horizontal ? 1 : 0,
          child: grow
              ? widget.child
              : Stack(
                  fit: .passthrough,
                  // 错误提示位于字段下方，不占用字段本身的高度。
                  clipBehavior: .none,
                  children: [
                    widget.child,
                    Positioned(top: '100%', left: 0, right: 0, child: _buildError(error, errorStyle)),
                  ],
                ),
        ),
      ],
    );
    return _FormItemScope(
      item: widget,
      child: grow
          ? _withErrorSpace(context, row, style, error, errorStyle, horizontal ? labelStyle.width : null)
          : Div(style: style, child: row),
    );
  }

  /// 整行和错误分开布局，长错误只推开下一项，不改变横向标签与输入框的中心对齐。
  Widget _withErrorSpace(
    BuildContext context,
    Widget row,
    Style? style,
    String? error,
    Style? errorStyle,
    Object? labelWidth,
  ) {
    style = style?.resolveEnvironment(context);
    final margin = style?.margin?.resolve(Directionality.of(context)) ?? EdgeInsets.zero;
    final reserve = margin.bottom > 0 ? margin.bottom : 0.0;
    return Div(
      style: reserve > 0 ? style!.copyWith(margin: margin.copyWith(bottom: 0)) : style,
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          row,
          Div(
            style: Style(
              direction: Directionality.of(context),
              padding: EdgeInsetsDirectional.only(start: labelWidth is num ? labelWidth.toDouble() : 0),
              minHeight: reserve,
            ),
            child: _buildError(error, errorStyle),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String? error, Style? errorStyle) {
    final visible = error?.isNotEmpty == true;
    if (visible) _lastError = error;
    if (_lastError == null) return const Div(style: Style(width: 0, height: 0));
    // 同名绑定也只有实际定位的那一项使用实时区域；其余错误可正常逐项阅读。
    final announce = widget.error == null && Form.maybeOf(context)?._reveal?.item == this;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: visible ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      curve: const Cubic(.23, 1, .32, 1),
      child: Div(
        style: errorStyle,
        // 退场仅保留绘制，立即移除过时的语义。
        semantics: !visible
            ? const Semantics(exclude: true)
            : announce
            ? const Semantics(properties: SemanticsProperties(liveRegion: true))
            : null,
        child: _lastError,
      ),
      builder: (context, value, child) {
        if (!visible && value == 0) return const Div(style: Style(width: 0, height: 0));
        return Div(
          style: Style(opacity: value, transform: Transform.scaleY(value), transformOrigin: .topCenter),
          child: child,
        );
      },
    );
  }
}

class const _FormItemScope({required final FormItem item, required super.child}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_FormItemScope oldWidget) => item != oldWidget.item;
}
