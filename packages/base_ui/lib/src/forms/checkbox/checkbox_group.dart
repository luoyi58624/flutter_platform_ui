import 'package:core_widgets/core_widgets.dart';

import '../../foundation/model_value.dart' show ModelValue, ModelValueMixin;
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
  static CheckboxGroupScope? maybeOf(BuildContext context, {bool listen = true}) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_CheckboxGroupInherited>()
        : context.getInheritedWidgetOfExactType<_CheckboxGroupInherited>();
    return inherited?.scope;
  }

  /// 读取最近分组，调用处必须位于分组子树内。
  static CheckboxGroupScope of(BuildContext context, {bool listen = true}) {
    final scope = maybeOf(context, listen: listen);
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
    } else if (hasElement(value)) {
      removeElement(value);
    } else {
      addElement(value);
    }
  }

  /// 判断业务值是否已选择。
  bool hasElement(Object? value) => modelValue.contains(value);

  /// 添加选项。半选项可要求确认已有选择，此时只通知调用方，不重复写入列表。
  void addElement(Object? value, {bool notifyIfSelected = false}) {
    final current = modelValue;
    if (!current.contains(value)) {
      if (disabledAdd) return;
      _state.setValue([...current, value as T]);
    } else if (notifyIfSelected) {
      widget.onChanged?.call(current);
    }
  }

  /// 移除业务值，以新列表触发更新。
  void removeElement(Object? value) {
    if (!disabledRemove && hasElement(value)) _state.setValue(modelValue.where((item) => item != value).toList());
  }

  /// 直接清空所有选择，不受交互下限约束。
  void clear() {
    if (modelValue.isNotEmpty) _state.setValue(<T>[]);
  }

  /// 已达到下限，交互选项应禁止继续取消。
  bool get disabledRemove => widget.min != null && modelValue.length <= widget.min!;

  /// 已达到上限，交互选项应禁止继续添加。
  bool get disabledAdd => widget.max != null && modelValue.length >= widget.max!;
}

class _CheckboxGroupInherited extends InheritedWidget {
  const _CheckboxGroupInherited({required this.scope, required super.child});

  final CheckboxGroupScope scope;

  @override
  bool updateShouldNotify(_CheckboxGroupInherited oldWidget) => true;
}
