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
  static CheckboxGroupState? maybeOf(BuildContext context, {bool listen = true, Object? option}) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_CheckboxGroupInherited>(aspect: option)
        : context.getInheritedWidgetOfExactType<_CheckboxGroupInherited>();
    return inherited?.scope;
  }

  /// 读取最近分组。单个选项传 [option]，全选、计数等依赖整组时省略。
  static CheckboxGroupState of(BuildContext context, {bool listen = true, Object? option}) {
    final scope = maybeOf(context, listen: listen, option: option);
    assert(scope != null, '当前 context 没有找到 CheckboxGroup');
    return scope!;
  }

  @override
  CheckboxGroupState<T> createState() => .new();
}

/// 多选项与表单共用同一份选择，通过 [CheckboxGroup.of] 或 GlobalKey 读写。
class CheckboxGroupState<T> extends State<CheckboxGroup<T>>
    with ModelValueMixin<CheckboxGroup<T>, List<T>>, FormModelValueMixin<CheckboxGroup<T>, List<T>> {
  /// 未传 value / modelValue 且不在表单内时，多选组从空集合开始。
  @override
  List<T> get defaultValue => <T>[];

  /// 表单 JSON 常把集合解成 `List<dynamic>`，统一转换为声明要求的 `List<T>`。
  @override
  List<T>? coerceFormValue(Object? raw) {
    if (raw is List<T>) return raw;
    return raw is Iterable ? .from(raw) : null;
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

  /// 当前选中值列表。
  List<T> get modelValue => value;

  /// 传集合时直接替换选择；传单值时按 min / max 限制切换。
  set modelValue(Object? value) {
    if (!mounted) return;
    if (value is Iterable) {
      setValue(.from(value));
    } else {
      toggleElement(value);
    }
  }

  /// 按最新模型处理一次交互，而不是信任上一帧的布尔值。返回确认后的状态，受限时返回 null。
  bool? toggleElement(Object? value) => _change(value, null);

  /// 判断业务值是否已选择。
  bool hasElement(Object? value) => _members.contains(value);

  /// 已选项检查下限，未选项检查上限。
  bool isLimited(Object? value) => hasElement(value) ? disabledRemove : disabledAdd;

  /// 添加未选中的选项。
  void addElement(Object? value) => _change(value, true);

  /// 移除业务值，以新列表触发更新。
  void removeElement(Object? value) => _change(value, false);

  /// 添加、移除和切换共用限制检查；一次请求只查询一次成员关系。
  bool? _change(Object? value, bool? requested) {
    if (!mounted) return null;
    final current = modelValue;
    final selected = hasElement(value);
    final next = requested ?? !selected;
    if (next == selected) return selected;
    if (next ? disabledAdd : disabledRemove) return null;
    setValue(next ? [...current, value as T] : current.where((item) => item != value).toList());
    return next;
  }

  /// 直接清空所有选择，不受交互下限约束。
  void clear() {
    if (mounted && value.isNotEmpty) setValue([]);
  }

  /// 已达到下限，交互选项应禁止继续取消。
  bool get disabledRemove => widget.min != null && _members.length <= widget.min!;

  /// 已达到上限，交互选项应禁止继续添加。
  bool get disabledAdd => widget.max != null && _members.length >= widget.max!;

  @override
  Widget build(BuildContext context) => _CheckboxGroupInherited(this, widget.child);
}

/// 选中集合与上下限是独立的失效条件。达到上限时只刷新未选项，下限则相反。
class _CheckboxGroupInherited extends InheritedModel<Object> {
  _CheckboxGroupInherited(this.scope, Widget child)
    : selected = scope._members,
      disabledAdd = scope.disabledAdd,
      disabledRemove = scope.disabledRemove,
      super(child: child);

  final CheckboxGroupState scope;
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
