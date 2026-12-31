import 'dart:collection';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderIndexedStack, RenderOffstage, RenderSliverFillViewport, RenderViewportBase;
import 'package:core_widgets/widgets.dart' show PageView;
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import 'rule.dart' show FormRule, RequiredFormRule;
import '../../app/index.dart' show Tokens;

part 'item.dart';
part 'reveal.dart';
part 'style.dart';

/// label 布局位置（对齐 element-plus label-position）。
enum FormLabelPosition { left, right, top }

/// 只登记持有编辑草稿的控件。接口不经表单入口导出，普通字段继续只走值通道。
@internal
abstract interface class FormEditor {
  /// 显式提交时确认合法候选；未完成的草稿保留在原处并返回提示。
  String? prepareFormSubmit();

  /// 只有显式提交失败才接焦；常规校验不移动用户的编辑位置。
  void focusFormError();
}

/// 表单容器：一个 Map 接管字段数据，负责统一校验、重置、清理错误。
///
/// 数据就地读写，不交换 Map 实例。实现 [ModelValue] 并混入 [FormModelValueMixin] 的组件放进
/// [FormItem] 后注册字段，并从该 Map 读取和写回值。
class Form extends StatefulWidget {
  const Form({
    super.key,
    required this.model,
    this.rules,
    this.labelWidth,
    this.labelPosition = .right,
    this.labelSuffix,
    required this.child,
  });

  /// 表单数据，须为能接收各字段值的可写 Map。外部更新需要刷新界面时调用 [FormState.setField]。
  final Map<String, dynamic> model;

  /// 表单规则，key 对应 [model] 的 key。
  final Map<String, List<FormRule>>? rules;

  final double? labelWidth;
  final FormLabelPosition labelPosition;

  /// label 后缀（如 '：'），仅拼接显示。
  final String? labelSuffix;

  final Widget child;

  /// 查找最近的表单，没有时返回 null。[listen] 为 true 时订阅表单数据与错误的变化，
  /// 指定 [prop] 时只订阅该字段；`initState` 里必须传 listen: false。
  static FormState? maybeOf(BuildContext context, {bool listen = false, String? prop}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<_FormScope>(aspect: prop)
        : context.getInheritedWidgetOfExactType<_FormScope>();
    return scope?.state;
  }

  /// 订阅表单的标签配置和规则，不订阅字段数据或校验结果。
  /// 品牌表单项可据此调整标签外观，编辑其他字段时不会重复重建标签。
  static FormState? configurationOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FormScope>(aspect: #configuration)?.state;

  /// 查找必需的表单。独立展示的表单项可使用 [maybeOf]。
  static FormState of(BuildContext context) {
    final result = maybeOf(context);
    assert(result != null, '当前 context 没有找到 Form 实例，如果祖先确定存在，请使用 Builder 转发 context');
    return result!;
  }

  @override
  State<Form> createState() => FormState();
}

class FormState extends State<Form> {
  final _fields = <String>{};
  final _fieldCounts = <String, int>{};
  final _controls = Map<State, String>.identity();
  bool _submitting = false;
  _FormReveal? _reveal;
  final _errorMessages = <String, String>{};

  Set<String> _changedFields = {};
  bool _resetFields = false;

  /// 区分普通重建与模型重置。即使字段值相同，编辑器也应在重置后丢弃未提交草稿。
  @internal
  Object get resetIdentity => _resetIdentity;
  Object _resetIdentity = Object();

  /// 已接入字段 prop 的实时只读视图。
  late final Set<String> fields = UnmodifiableSetView(_fields);

  /// 校验错误的实时只读视图，key 是 prop。
  late final Map<String, String> errorMessages = UnmodifiableMapView(_errorMessages);

  /// 当前 model 传入时的浅拷贝，[reset] 恢复其中的字段。
  late Map<String, dynamic> _initial;

  Map<String, dynamic> get formData => widget.model;

  @override
  void initState() {
    super.initState();
    _initial = Map.from(widget.model);
  }

  @override
  void didUpdateWidget(Form oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.model, oldWidget.model)) {
      _reveal?.stop();
      _resetIdentity = Object();
      _initial = Map.from(widget.model);
      _errorMessages.clear();
    }
  }

  /// 同一个 prop 可以有多个绑定控件。
  @internal
  void registerField(String prop, State field) {
    _controls[field] = prop;
    _fieldCounts.update(prop, (count) => count + 1, ifAbsent: () => 1);
    _fields.add(prop);
  }

  /// 最后一个绑定控件退出时，移除该字段及其校验错误。
  @internal
  void unregisterField(String prop, State field) {
    if (_reveal?.control == field) _reveal?.stop();
    _controls.remove(field);
    final count = _fieldCounts[prop]!;
    if (count > 1) {
      _fieldCounts[prop] = count - 1;
      return;
    }
    _fieldCounts.remove(prop);
    _fields.remove(prop);
    if (_errorMessages.remove(prop) != null) _refreshField(prop);
  }

  /// 复用普通改值已安排的刷新。换绑、卸载和切换焦点节点可能发生在构建阶段。
  void _refreshField(String prop) {
    if (_changedFields.contains(prop)) return;
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) setState(() => _changedFields.add(prop));
      });
    } else {
      setState(() => _changedFields.add(prop));
    }
  }

  /// 就地修改 [Form.model] 并刷新表单。模型拒绝写入时抛出 [ArgumentError]。
  void setField(String prop, Object? value) {
    try {
      widget.model[prop] = value;
    } on Error catch (error) {
      if (error is! TypeError && error is! UnsupportedError) rethrow;
      throw ArgumentError('Form 无法写入字段 "$prop"，传入值类型为 ${value.runtimeType}。请使用可写且能接收字段值的 Map<String, dynamic>。');
    }
    setState(() => _changedFields.add(prop));
  }

  /// 显式确认编辑中的输入并校验，适合保存按钮。成功时可直接读取 [formData]。
  ///
  /// 按提交时的可见草稿校验，不先触发失焦舍入或限幅。失败时优先保留不能
  /// 提交的草稿（如单独负号），否则显露当前页首项错误。隐藏字段仍参与校验，
  /// 但不跳转页签、不夺走前台路由的焦点。输入框或首个可用选项同时
  /// 接焦，持焦期间会在键盘弹出或窗口变化后重新显露；主动离开后不再跟随。
  /// 合法的输入法候选仍按输入规则写回，触发正常的 onChanged。
  /// 不是事务：其他字段有错时不回滚合法编辑。回调重入提交时返回 false。
  bool submit() {
    if (_submitting) return false;
    _submitting = true;
    try {
      final errors = <String, String>{};
      State? pending;
      // 先结束全部候选再执行跨字段规则，避免读到半新半旧的模型。
      for (final entry in _controls.entries.toList()) {
        if (entry.key case FormEditor editor) {
          if (editor.prepareFormSubmit() case final error?) {
            pending ??= entry.key;
            errors[entry.value] = error;
          }
        }
      }
      if (_validate(errors)) return true;
      _revealError(pending);
      return false;
    } finally {
      _submitting = false;
    }
  }

  /// 先保护不能写回的草稿：跳到其他错误会触发失焦并把它还原为旧值。
  void _revealError(State? pending) {
    _reveal?.stop();
    for (final entry in _controls.entries) {
      final control = entry.key;
      if (pending != null && !identical(control, pending)) continue;
      final prop = entry.value;
      if (!_errorMessages.containsKey(prop) || !_FormReveal.canPresent(control)) continue;
      (_reveal ??= _FormReveal()).show(control);
      // 上一项已修正时，这条既有错误可能第一次成为需要读屏提示的首错。
      _refreshField(prop);
      return;
    }
  }

  @override
  void dispose() {
    _reveal?.stop();
    super.dispose();
  }

  /// 只校验已写入模型的值，不打断输入法。提交编辑中的内容请使用 [submit]。
  bool validate() => _validate({});

  bool _validate(Map<String, String> errors) {
    for (final prop in _fields.toList()) {
      if (errors.containsKey(prop)) continue;
      if (_firstError(prop) case final error?) errors[prop] = error;
    }
    _updateErrors(errors);
    return errors.isEmpty;
  }

  String? _firstError(String prop) {
    for (final rule in widget.rules?[prop] ?? const <FormRule>[]) {
      if (!rule.validator(rule, formData[prop])) return rule.message;
    }
    return null;
  }

  /// 用户改值或将无效草稿修正为原值时，仅复验已报错字段。外部赋值、重置不触发校验。
  @internal
  void recheckError(String prop) {
    if (_submitting || !_errorMessages.containsKey(prop)) return;
    final error = _firstError(prop);
    if (_errorMessages[prop] == error) return;
    if (error == null) {
      if (prop == _controls[_reveal?.control]) _reveal?.stop();
      _errorMessages.remove(prop);
    } else {
      _errorMessages[prop] = error;
    }
    _refreshField(prop);
  }

  void _updateErrors(Map<String, String> errors) {
    if (!errors.containsKey(_controls[_reveal?.control])) _reveal?.stop();
    final changed = {...errors.keys, ..._errorMessages.keys}
      ..removeWhere((prop) => errors[prop] == _errorMessages[prop]);
    // 旧首错的消息可能没变，但它不再是下一次提交需要播报的目标。
    final previous = _errorMessages.keys.firstOrNull;
    if (previous != null && previous != errors.keys.firstOrNull) changed.add(previous);
    if (changed.isEmpty) return;
    setState(() {
      _changedFields.addAll(changed);
      _errorMessages
        ..clear()
        ..addAll(errors);
    });
  }

  /// 将当前 model 的字段恢复到首次接入该实例时的值，并清空错误。
  void reset() {
    _reveal?.stop();
    widget.model
      ..clear()
      ..addAll(_initial);
    _resetIdentity = Object();
    _errorMessages.clear();
    setState(() => _resetFields = true);
  }

  /// 清理校验错误。
  void clearValidate() => _updateErrors(const {});

  @override
  Widget build(BuildContext context) {
    final scope = _FormScope(
      state: this,
      configuration: widget,
      changedFields: _changedFields,
      resetFields: _resetFields,
      child: widget.child,
    );
    _changedFields = {};
    _resetFields = false;
    return scope;
  }
}

/// 一帧内的多次写入合并通知。父级重新配置 Form 时重新读取模型、规则与标签。
class _FormScope extends InheritedModel<Object> {
  const _FormScope({
    required this.state,
    required this.configuration,
    required this.changedFields,
    required this.resetFields,
    required super.child,
  });

  final FormState state;
  final Form configuration;
  final Set<String> changedFields;
  final bool resetFields;

  @override
  bool updateShouldNotify(_FormScope oldWidget) =>
      configuration != oldWidget.configuration || resetFields || changedFields.isNotEmpty;

  @override
  bool updateShouldNotifyDependent(_FormScope oldWidget, Set<Object> dependencies) =>
      configuration != oldWidget.configuration ||
      (resetFields && dependencies.any((aspect) => aspect is String)) ||
      dependencies.any(changedFields.contains);
}
