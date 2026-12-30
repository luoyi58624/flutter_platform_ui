import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

import '../../basic/button.dart' show Button;
import '../../overlays/dialog/actions.dart';
import '../../overlays/dialog/dialog.dart';
import '../form/index.dart' show FormModelValueMixin;

/// 对话框内独立于业务值的选择草稿。只有基础字段收到确认结果后才提交。
class PickerSession<T extends Object> extends ChangeNotifier implements ValueListenable<T> {
  PickerSession._(this.initial, this._normalize) : _value = initial;
  final T? Function(T) _normalize;
  T _value;
  bool _active = true;
  ModalRoute<bool>? _route;

  /// 本次打开时的合法初值，不随草稿变化。
  final T initial;

  /// 当前草稿和有效状态；过期会话的 select 不再生效。
  @override
  T get value => _value;
  bool get active => _active;

  /// 只更新本会话，边界/步长仍由字段统一解析。
  void select(T next) {
    if (!_active) return;
    final resolved = _normalize(next);
    if (resolved == null || resolved == _value) return;
    _value = resolved;
    notifyListeners();
  }

  /// 在所属对话框内构建草稿内容并登记路由。品牌显示器应使用此入口，
  /// 使禁用、外部模型变化和字段卸载只取消本会话，不误关覆盖其上的其他路由。
  Widget build(Widget Function(BuildContext context, T value) builder) => Builder(
    builder: (context) {
      _route ??= ModalRoute.of<bool>(context);
      return ValueListenableBuilder<T>(valueListenable: this, builder: (context, value, _) => builder(context, value));
    },
  );

  /// 取消立即禁止旧回调；路由移除延迟到帧末，避免构建/销毁时修改 Navigator。
  void _cancel() {
    if (!_active) return;
    _active = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final route = _route;
      if (route != null && route.isActive) route.navigator?.removeRoute(route, false);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

/// 日期、时间等确认式选择字段的无品牌内核。值/表单、焦点、互斥打开与过期会话门禁共用。
abstract class PickerField<T extends Object> extends ModelValue<T?> {
  const PickerField({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.disabled = false,
    this.readOnly = false,
    this.autofocus = false,
    this.focusNode,
    this.placeholder = '',
    this.semanticLabel,
    this.confirmText = 'OK',
    this.cancelText = 'Cancel',
    this.style,
  });

  /// 禁用不获取焦点；只读可聚焦，但不打开或修改。
  final bool disabled, readOnly;

  /// 初次挂载时是否请求焦点；外部节点由传入方释放。
  final bool autofocus;
  final FocusNode? focusNode;

  /// 空值时显示的文字和触发器的读屏名称。
  final String placeholder;
  final String? semanticLabel;

  /// 默认面板的操作文案。自定义 [showPicker] 可改用品牌自己的本地化资源。
  final String confirmText, cancelText;

  /// 字段触发器样式，不参与草稿对话框的布局。
  final Style? style;

  /// 解析一个合法值；无候选时返回 null，不打开对话框。
  T? resolve(T? requested);

  /// 不包括主题的业务约束标识。变更时取消旧会话，防止使用过期边界提交。
  Object? get pickerConfiguration;

  /// 默认触发器文字格式。
  String format(T value);

  /// 草稿面板。只能调用 session.select，不能直接修改业务值。
  Widget buildPanel(BuildContext context, PickerSession<T> session);

  /// 品牌可替换触发器的内容与外观，交互仍使用 state.buildTrigger。
  Widget buildTrigger(BuildContext context, PickerFieldState<T> state) => state.buildTrigger(
    context,
    style:
        style ??
        const .new(
          minWidth: 120,
          minHeight: 40,
          padding: .symmetric(horizontal: 10, vertical: 8),
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          bgColor: .new(0xffffffff),
          color: .new(0xff24324a),
          border: .all(borderColor: .new(0xffc2cddd)),
          borderRadius: .all(.circular(6)),
          onFocus: .new(border: .all(borderColor: .new(0xff2861dd))),
          onDisabled: .new(bgColor: .new(0xfff4f7fc), opacity: .6),
        ),
  );

  /// 默认使用基础对话框。品牌只组合面板和确认操作，不复制路由/草稿生命周期。
  Future<bool> showPicker(BuildContext context, PickerSession<T> session) async =>
      await Dialog.show<bool>(
        context,
        constraints: BoxConstraints(maxWidth: 328),
        builder: (context) => DialogActions(
          builder: (context, actions) => Div(
            style: const Style(padding: .all(16)),
            child: Column(
              mainAxisSize: .min,
              spacing: 12,
              children: [
                session.build((context, _) => buildPanel(context, session)),
                Row(
                  mainAxisAlignment: .end,
                  spacing: 8,
                  children: [
                    Button(onTap: (_) => actions.cancel(), child: cancelText),
                    Button(onTap: (_) => actions.confirm(), child: confirmText),
                  ],
                ),
              ],
            ),
          ),
        ),
      ) ==
      true;
}

/// 确认式字段的统一操作入口。open 返回本次确认结果，取消或过期时返回 null。
class PickerFieldState<T extends Object> extends State<PickerField<T>>
    with ModelValueMixin<PickerField<T>, T?>, FormModelValueMixin<PickerField<T>, T?> {
  final _focus = FocusNode(debugLabel: 'PickerField');
  PickerSession<T>? _session;

  /// 主焦点由外部或字段持有；不因对话框重建更换。
  FocusNode get triggerFocusNode => widget.focusNode ?? _focus;

  /// 当前约束是否至少存在一个候选，空范围与显式禁用一样不建立激活入口。
  bool get hasCandidates => widget.resolve(value) != null;
  bool get enabled => !widget.disabled && !widget.readOnly && hasCandidates;
  bool get isOpen => _session?.active ?? false;
  String? get validationError => formError;
  String get displayText => value == null ? widget.placeholder : widget.format(widget.resolve(value) ?? value!);

  /// 防止重复打开；只有有效会话的确认才提交一次。外部改值、禁用和卸载均使结果失效。
  Future<T?> open() async {
    if (!mounted || !enabled || _session != null) return null;
    final initial = widget.resolve(value);
    if (initial == null) return null;
    final session = PickerSession<T>._(initial, (value) => widget.resolve(value));
    setState(() => _session = session);
    try {
      final accepted = await widget.showPicker(context, session);
      if (!mounted || !enabled || !session.active || !accepted) return null;
      final next = widget.resolve(session.value);
      setState(() => _session = null);
      session._active = false;
      if (next != null) setValue(next);
      return next;
    } finally {
      session._active = false;
      if (mounted && identical(_session, session)) setState(() => _session = null);
      session.dispose();
    }
  }

  @override
  void didChangeValue(T? previous) {
    _session?._cancel();
  }

  @override
  void didUpdateWidget(covariant PickerField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!enabled || oldWidget.pickerConfiguration != widget.pickerConfiguration) _session?._cancel();
  }

  /// 触发器接住原输入框的焦点，避免关闭选择层时重新唤起旧输入法。
  /// 只在真实激活时交接，不在路由返回后抢焦，也不改变程序化 open 的焦点策略。
  void _activate() {
    if (!mounted || !enabled || _session != null) return;
    if (!triggerFocusNode.hasPrimaryFocus) triggerFocusNode.requestFocus();
    open();
  }

  /// 建立默认按钮语义、Enter/空格激活和唯一焦点边界，品牌只提供 style/child。
  Widget buildTrigger(BuildContext context, {Style? style, Object? child}) => Div(
    focusNode: triggerFocusNode,
    autofocus: widget.autofocus,
    disabled: widget.disabled || !hasCandidates,
    style: style ?? widget.style,
    event: Button.wrapEvent(onTap: (_) => _activate()),
    semantics: Semantics(
      container: true,
      mergeDescendants: true,
      button: true,
      enabled: !widget.disabled && hasCandidates,
      label: widget.semanticLabel,
      value: displayText,
      onTap: enabled ? _activate : null,
    ),
    child: child ?? ExcludeSemantics(child: Div(child: displayText)),
  );

  @override
  Widget build(BuildContext context) => widget.buildTrigger(context, this);

  @override
  void dispose() {
    _session?._cancel();
    _focus.dispose();
    super.dispose();
  }
}
