import 'dart:collection';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart' show SchedulerPhase;

import '../../official_widgets.dart';

import 'rule.dart' show ElFormRule;

export 'item.dart' show ElFormItem;
export 'model_value.dart' show ElFormModelValueMixin;
export 'rule.dart' show ElFormRule, ElRangeFormRule, ElRequiredFormRule;

/// label 布局位置（对齐 element-plus label-position）。
enum ElFormLabelPosition { left, right, top }

/// 表单容器：一个 Map 接管字段数据，负责统一校验、重置、清理错误。
///
/// 数据就地读写，不交换 Map 实例。实现 [ElModelValue] 并混入 [ElFormModelValueMixin] 的组件放进
/// [ElFormItem] 后注册字段，并从该 Map 读取和写回值。
class ElForm extends StatefulWidget {
  const ElForm({
    super.key,
    required this.model,
    this.rules,
    this.labelWidth,
    this.labelPosition = .right,
    this.labelSuffix,
    required this.child,
  });

  /// 表单数据，须为能接收各字段值的可写 Map。外部更新需要刷新界面时调用 [ElFormState.setField]。
  final Map<String, dynamic> model;

  /// 表单规则，key 对应 [model] 的 key。
  final Map<String, List<ElFormRule>>? rules;

  final double? labelWidth;
  final ElFormLabelPosition labelPosition;

  /// label 后缀（如 '：'），仅拼接显示。
  final String? labelSuffix;

  final Widget child;

  /// 查找最近的表单，没有时返回 null。[listen] 为 true 时订阅表单数据与错误的变化，
  /// 指定 [prop] 时只订阅该字段；`initState` 里必须传 listen: false。
  static ElFormState? maybeOf(BuildContext context, {bool listen = false, String? prop}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<_FormScope>(aspect: prop)
        : context.getInheritedWidgetOfExactType<_FormScope>();
    return scope?.state;
  }

  /// 表单项只依赖父级传入的标签配置和规则，编辑其他字段无需重建标签。
  @internal
  static ElFormState? configurationOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FormScope>(aspect: #configuration)?.state;

  /// 查找必需的表单。独立展示的表单项可使用 [maybeOf]。
  static ElFormState of(BuildContext context) {
    final result = maybeOf(context);
    assert(result != null, '当前 context 没有找到 ElForm 实例，如果祖先确定存在，请使用 Builder 转发 context');
    return result!;
  }

  /// 表单项样式 token，可用于覆写默认外观
  static const $itemStyle = '--el-form-item-style';

  /// 自定义 label 样式 token
  static const $itemLabelStyle = '--el-form-item-label-style';

  /// 自定义 error 样式 token
  static const $itemErrorStyle = '--el-form-item-error-style';

  @override
  State<ElForm> createState() => ElFormState();
}

class ElFormState extends State<ElForm> {
  final _fields = <String>{};
  final _fieldCounts = <String, int>{};
  final _errorMessages = <String, String>{};

  Set<String> _changedFields = {};
  bool _resetFields = false;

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
  void didUpdateWidget(ElForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.model, oldWidget.model)) {
      _initial = Map.from(widget.model);
      _errorMessages.clear();
    }
  }

  /// 同一个 prop 可以有多个绑定控件。
  @internal
  void registerField(String prop) {
    _fieldCounts.update(prop, (count) => count + 1, ifAbsent: () => 1);
    _fields.add(prop);
  }

  /// 最后一个绑定控件退出时，移除该字段及其校验错误。
  @internal
  void unregisterField(String prop) {
    final count = _fieldCounts[prop]!;
    if (count > 1) {
      _fieldCounts[prop] = count - 1;
      return;
    }
    _fieldCounts.remove(prop);
    _fields.remove(prop);
    if (_errorMessages.remove(prop) != null) {
      // 换绑和卸载可能发生在构建阶段，帧后再通知仍挂载的错误槽。
      void refresh() {
        if (mounted) setState(() => _changedFields.add(prop));
      }

      final binding = WidgetsBinding.instance;
      if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        binding.addPostFrameCallback((_) => refresh());
      } else {
        refresh();
      }
    }
  }

  /// 就地修改 [ElForm.model] 并刷新表单。模型拒绝写入时抛出 [ArgumentError]。
  void setField(String prop, Object? value) {
    try {
      widget.model[prop] = value;
    } on Error catch (error) {
      if (error is! TypeError && error is! UnsupportedError) rethrow;
      throw ArgumentError('ElForm 无法写入字段 "$prop"，传入值类型为 ${value.runtimeType}。请使用可写且能接收字段值的 Map<String, dynamic>。');
    }
    setState(() => _changedFields.add(prop));
  }

  /// 校验：对每个已接入字段跑 [ElForm.rules]，全部通过返回 true。
  bool validate() {
    final errors = <String, String>{};
    for (final prop in _fields.toList()) {
      for (final rule in widget.rules?[prop] ?? const <ElFormRule>[]) {
        if (!rule.validator(rule, formData[prop])) {
          errors[prop] = rule.message;
          break;
        }
      }
    }
    _updateErrors(errors);
    return errors.isEmpty;
  }

  void _updateErrors(Map<String, String> errors) {
    final changed = {...errors.keys, ..._errorMessages.keys}
      ..removeWhere((prop) => errors[prop] == _errorMessages[prop]);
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
    widget.model
      ..clear()
      ..addAll(_initial);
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

/// 一帧内的多次写入合并通知。父级重新配置 ElForm 时重新读取模型、规则与标签。
class _FormScope extends InheritedModel<Object> {
  const _FormScope({
    required this.state,
    required this.configuration,
    required this.changedFields,
    required this.resetFields,
    required super.child,
  });

  final ElFormState state;
  final ElForm configuration;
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
