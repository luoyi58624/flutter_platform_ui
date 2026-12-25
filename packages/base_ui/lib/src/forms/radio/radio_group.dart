import 'package:core_widgets/core_widgets.dart';

import '../../foundation/model_value.dart' show ModelValue, ModelValueMixin;
import '../form/index.dart' show FormModelValueMixin;

/// 绑定单选值，选项和布局由调用方组合。自定义选项通过 [RadioGroup.of] 读写分组值。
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
  static RadioGroupScope? maybeOf(BuildContext context, {bool listen = true}) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_RadioGroupInherited>()
        : context.getInheritedWidgetOfExactType<_RadioGroupInherited>();
    return inherited?.scope;
  }

  /// 读取最近的分组，调用处必须位于分组子树内。
  static RadioGroupScope of(BuildContext context, {bool listen = true}) {
    final scope = maybeOf(context, listen: listen);
    assert(scope != null, '当前 context 没有找到 RadioGroup');
    return scope!;
  }

  @override
  State<RadioGroup<T>> createState() => _RadioGroupState<T>();
}

class _RadioGroupState<T> extends State<RadioGroup<T>>
    with ModelValueMixin<RadioGroup<T>, T?>, FormModelValueMixin<RadioGroup<T>, T?> {
  late final _scope = RadioGroupScope<T>._(this);

  @override
  Widget build(BuildContext context) => _RadioGroupInherited(scope: _scope, child: widget.child);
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

class _RadioGroupInherited extends InheritedWidget {
  const _RadioGroupInherited({required this.scope, required super.child});

  final RadioGroupScope scope;

  @override
  bool updateShouldNotify(_RadioGroupInherited oldWidget) => true;
}
