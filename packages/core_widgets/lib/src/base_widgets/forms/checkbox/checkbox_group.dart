import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';

import '../form/index.dart' show FormModelValueMixin;

/// 绑定多选值并限制选中数量，子项的布局由调用方组合。
class const CheckboxGroup<T>({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 用户交互时允许的最少选择数量。
  final int? min,

  /// 用户交互时允许的最多选择数量。
  final int? max,

  /// 任意布局与自定义选项子树。
  required final Widget child,
}) extends ModelValue<List<T>> {
  this
    : assert(min == null || min >= 0),
      assert(max == null || max >= 0),
      assert(min == null || max == null || min <= max);

  /// 查找最近分组，listen 控制是否订阅变化，组外返回 null。
  /// 选项传 [option] 仅订阅自己的选中、可用状态；不传时跟随整个分组。
  static CheckboxGroupScope? maybeOf(BuildContext context, {bool listen = true, Object? option}) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_CheckboxGroupInherited>(aspect: option)
        : context.getInheritedWidgetOfExactType<_CheckboxGroupInherited>();
    return inherited?.scope;
  }

  /// 读取最近分组。单个选项传 [option]，全选、计数等依赖整组时省略。
  static CheckboxGroupScope of(BuildContext context, {bool listen = true, Object? option}) {
    final scope = maybeOf(context, listen: listen, option: option);
    assert(scope != null, '当前 context 没有找到 CheckboxGroup');
    return scope!;
  }

  @override
  CheckboxGroupState<T> createState() => CheckboxGroupState<T>();
}

/// 多选分组的值和表单绑定，可通过 GlobalKey 直接读写。
class CheckboxGroupState<T> extends State<CheckboxGroup<T>>
    with ModelValueMixin<CheckboxGroup<T>, List<T>>, FormModelValueMixin<CheckboxGroup<T>, List<T>> {
  /// 未传 value / modelValue 且不在表单内时，多选组从空集合开始。
  @override
  List<T> get defaultValue => <T>[];

  /// 表单 JSON 常把集合解成 `List<dynamic>`，统一转换为声明要求的 `List<T>`。
  @override
  List<T>? coerceFormValue(Object? raw) {
    if (raw is List<T>) return raw;
    return raw is Iterable ? List<T>.from(raw) : null;
  }

  // 每批选择只建立一次按值索引，分组订阅、数量限制及批量构建时的成员查询共用。
  Set<T>? _index;
  Set<T> get _members => _index ??= value.toSet();

  @override
  void didChangeValue(List<T> previous) {
    _index = null;
    super.didChangeValue(previous);
  }

  @override
  void didUpdateWidget(CheckboxGroup<T> oldWidget) {
    _index = null;
    super.didUpdateWidget(oldWidget);
  }

  /// 与后代查到的作用域使用同一份模型。
  late final scope = CheckboxGroupScope<T>._(this);

  @override
  Widget build(BuildContext context) => _CheckboxGroupInherited(scope: scope, child: widget.child);
}

/// 多选组的模型读写入口，沿用集合增删与数量限制标志。
class CheckboxGroupScope<T> {
  CheckboxGroupScope._(this._state);

  final CheckboxGroupState<T> _state;

  /// 当前分组配置。
  CheckboxGroup<T> get widget => _state.widget;

  /// 当前选中值列表。
  List<T> get modelValue => _state.value;

  /// 传集合时直接替换选择；传单值时按 min / max 限制切换。
  set modelValue(Object? value) {
    if (value is Iterable) {
      _state.setValue(List<T>.from(value));
    } else {
      toggleElement(value);
    }
  }

  /// 按最新模型处理一次交互，而不是信任上一帧的布尔值。返回确认后的状态，受限时返回 null。
  /// 半选项总是请求确认，已在组内时即使达到上限也能解除半选。
  bool? toggleElement(Object? value, {bool indeterminate = false}) =>
      _change(value, indeterminate ? true : null, notifyIfSelected: indeterminate);

  /// 判断业务值是否已选择。
  bool hasElement(Object? value) => _state._members.contains(value);

  /// 本次切换是否受数量限制。已在组内的半选项只需确认，不受下限限制。
  bool isLimited(Object? value, {bool indeterminate = false}) {
    if (widget.min == null && widget.max == null) return false;
    return hasElement(value) ? !indeterminate && disabledRemove : disabledAdd;
  }

  /// 添加选项。半选项可要求确认已有选择，此时只通知调用方，不重复写入列表。
  void addElement(Object? value, {bool notifyIfSelected = false}) =>
      _change(value, true, notifyIfSelected: notifyIfSelected);

  /// 移除业务值，以新列表触发更新。
  void removeElement(Object? value) => _change(value, false);

  /// 添加、移除和切换共用限制检查；一次请求只查询一次成员关系。
  bool? _change(Object? value, bool? requested, {bool notifyIfSelected = false}) {
    final current = modelValue;
    final selected = hasElement(value);
    final next = requested ?? !selected;
    if (next == selected) {
      if (selected && notifyIfSelected) widget.onChanged?.call(current);
      return selected;
    }
    if (next ? disabledAdd : disabledRemove) return null;
    _state.setValue(next ? [...current, value as T] : current.where((item) => item != value).toList());
    return next;
  }

  /// 直接清空所有选择，不受交互下限约束。
  void clear() {
    if (modelValue.isNotEmpty) _state.setValue(<T>[]);
  }

  /// 已达到下限，交互选项应禁止继续取消。
  bool get disabledRemove => widget.min != null && _state._members.length <= widget.min!;

  /// 已达到上限，交互选项应禁止继续添加。
  bool get disabledAdd => widget.max != null && _state._members.length >= widget.max!;
}

/// 选中集合与上下限是独立的失效条件。达到上限时只刷新未选项，下限则相反。
class _CheckboxGroupInherited extends InheritedModel<Object> {
  _CheckboxGroupInherited({required this.scope, required super.child})
    : selected = scope._state._members,
      disabledAdd = scope.disabledAdd,
      disabledRemove = scope.disabledRemove;

  final CheckboxGroupScope scope;
  final Set<Object?> selected;
  final bool disabledAdd;
  final bool disabledRemove;

  @override
  bool updateShouldNotify(_CheckboxGroupInherited oldWidget) => true;

  @override
  bool updateShouldNotifyDependent(_CheckboxGroupInherited oldWidget, Set<Object> dependencies) {
    for (final option in dependencies) {
      final checked = selected.contains(option);
      if (checked != oldWidget.selected.contains(option)) return true;
      if (checked ? disabledRemove != oldWidget.disabledRemove : disabledAdd != oldWidget.disabledAdd) return true;
    }
    return false;
  }
}
