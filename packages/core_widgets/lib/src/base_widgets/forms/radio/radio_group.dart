import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';

import '../form/index.dart' show FormModelValueMixin;
import 'radio.dart' show RadioTraversalPolicy;

/// 绑定单选值，选项和布局由调用方组合。自定义选项通过 [RadioGroup.of] 读写分组值。
/// 按 Tab 进入已选项或第一个可遍历项；方向键循环改选，空格沿用选项的激活行为。
class const RadioGroup<T>({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 是否保留当前选择；设为 false 时再次选择同值会清空。
  final bool required = true,

  /// 任意布局与自定义选项子树。
  required final Widget child,
}) extends ModelValue<T?> {
  /// 查找最近的分组，组外返回 null。仅写入时可设 listen 为 false。
  /// 选项传 [option] 仅订阅自己的选中、可用状态；不传时跟随整个分组。
  static RadioGroupScope? maybeOf(BuildContext context, {bool listen = true, Object? option}) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_RadioGroupInherited>(aspect: option)
        : context.getInheritedWidgetOfExactType<_RadioGroupInherited>();
    return inherited?.scope;
  }

  /// 读取最近的分组。单个选项传 [option]，依赖整组值时省略。
  static RadioGroupScope of(BuildContext context, {bool listen = true, Object? option}) {
    final scope = maybeOf(context, listen: listen, option: option);
    assert(scope != null, '当前 context 没有找到 RadioGroup');
    return scope!;
  }

  @override
  State<RadioGroup<T>> createState() => _RadioGroupState<T>();
}

class _RadioGroupState<T> extends State<RadioGroup<T>>
    with ModelValueMixin<RadioGroup<T>, T?>, FormModelValueMixin<RadioGroup<T>, T?> {
  late final _scope = RadioGroupScope<T>._(this);
  final _traversal = RadioTraversalPolicy();

  @override
  Widget build(BuildContext context) => _RadioGroupInherited(
    scope: _scope,
    child: FocusTraversalGroup(policy: _traversal, child: widget.child),
  );
}

/// 单选组的模型读写入口，自定义选项无需登记即可选择。
class RadioGroupScope<T> {
  RadioGroupScope._(this._state);

  final _RadioGroupState<T> _state;

  /// 当前分组配置。
  RadioGroup<T> get widget => _state.widget;

  /// 当前选中值，null 表示未选择。
  T? get modelValue => _state.value;

  /// 修改选中值，按 [RadioGroup.required] 决定同值是否取消选择。
  set modelValue(T? value) => _state.setValue(!widget.required && value == modelValue ? null : value);
}

/// 不从可变 scope 反读旧值；保存本帧快照才知道哪两个选项需要更新。
class _RadioGroupInherited extends InheritedModel<Object> {
  _RadioGroupInherited({required this.scope, required super.child})
    : selected = scope.modelValue,
      required = scope.widget.required;

  final RadioGroupScope scope;
  final Object? selected;
  final bool required;

  @override
  bool updateShouldNotify(_RadioGroupInherited oldWidget) => true;

  @override
  bool updateShouldNotifyDependent(_RadioGroupInherited oldWidget, Set<Object> dependencies) =>
      required != oldWidget.required ||
      (selected != oldWidget.selected &&
          (dependencies.contains(selected) || dependencies.contains(oldWidget.selected)));
}
