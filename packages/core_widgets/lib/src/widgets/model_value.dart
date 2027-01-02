import '../../flutter_widgets.dart';

/// 支持双向绑定的组件类型
enum ModelValueType {
  /// 支持单个数据的双向绑定
  single,

  /// 支持多个数据的双向绑定
  multi,
}

/// 双向绑定组件的基类。
///
/// - [value]：受控值。用户操作只通过 [onChanged] 请求改变，父级回传后才生效；
/// - [modelValue]：组件与外部 `ValueNotifier` 自动双向同步，不必提供 [onChanged]；
/// - 两者都不传：由组件自行管理，支持表单的组件也可以交给表单管理。
///
/// [value] 与 [modelValue] 二选一，都不传时组件从 [ModelValueMixin.defaultValue] 开始。
///
/// ```dart
/// class MySwitch extends ModelValue<bool> {
///   const MySwitch({super.key, super.value, super.modelValue, super.onChanged});
///
///   @override
///   State<MySwitch> createState() => _MySwitchState();
/// }
///
/// class _MySwitchState extends State<MySwitch> with ModelValueMixin<MySwitch, bool> {
///   @override
///   bool get defaultValue => false;
///
///   @override
///   Widget build(BuildContext context) => Div(
///     event: .new(onTap: (_) => setValue(!value)),
///     child: value ? '开启' : '关闭',
///   );
/// }
/// ```
abstract class ModelValue<D> extends StatefulWidget {
  const ModelValue({super.key, this.value, this.modelValue, this.onChanged})
    : assert(value == null || modelValue == null, 'value 与 modelValue 互斥，二选一');

  /// 受控值。父级不回传新值时保持原值，父级更新此参数不会触发 [onChanged]。
  ///
  /// 可空类型 `D` 下 `null` 等同于未传；需要受控的空值时请用 [modelValue]。
  final D? value;

  /// 双向同步的外部模型：用户操作写回它，它被外部改动时组件跟随。
  final ValueNotifier<D>? modelValue;

  /// 受控时报告请求值；其他模式报告用户已提交的值及 [modelValue] 的外部变化。
  final ValueChanged<D>? onChanged;
}

/// [ModelValue] 的状态实现，混入组件的 [State]，不接管 `build`。
///
/// 用 [value] 读取当前值，用 [setValue] 报告用户操作。
mixin ModelValueMixin<T extends ModelValue<D>, D> on State<T> {
  late D _value;
  int _revision = 0;

  /// 当前值。
  D get value => _value;

  /// 没有传入 [ModelValue.value] 和 [ModelValue.modelValue] 时的初始值。
  ///
  /// 可空类型 `D` 默认为 `null`；不可空类型必须覆写，否则未传值时抛出错误。
  @protected
  D get defaultValue {
    if (null is D) return null as D;
    throw FlutterError('$runtimeType 未传 value 或 modelValue，需要覆写 defaultValue 提供初始值。');
  }

  /// 组件创建时的初始值：依次取 [ModelValue.modelValue]、[ModelValue.value]、[defaultValue]。
  ///
  /// 在 `initState` 里读取，供表单等外部数据源覆写；组件自己的缺省值请覆写 [defaultValue]。
  @protected
  D get initialValue {
    final model = widget.modelValue;
    return model != null ? model.value : (widget.value ?? defaultValue);
  }

  /// 当前值变化后调用，用户改值、外部改值都会调用。
  ///
  /// 用于把值同步进组件内部状态，例如把文本写进编辑器。
  @protected
  void didChangeValue(D previous) {}

  /// 通知值变化；需要等待异步回调的宿主可覆写此方法。
  @protected
  void notifyChanged(D next) => widget.onChanged?.call(next);

  /// 受控时只发出请求。其他模式先提交，再报告最终值；卸载后忽略迟到的写入。
  void setValue(D next) {
    if (!mounted || next == _value) return;
    if (widget.value != null) return notifyChanged(next);
    // 监听器可在写回期间同步校正模型，内层已经报告了新值，外层不能再报告旧请求。
    final revision = _revision + 1;
    commitValue(next);
    if (_revision == revision) notifyChanged(next);
  }

  /// 写入已确认的值并同步模型，不再触发变化回调。
  ///
  /// 异步宿主可以等待回调成功后直接提交，但不能替受控组件的父级确认。
  @protected
  void commitValue(D next) {
    if (widget.value == null && _update(next)) widget.modelValue?.value = next;
  }

  /// 外部数据源写入（例如表单重置）：更新组件，不写回模型，不调用 [ModelValue.onChanged]。
  @protected
  void receiveValue(D next) => _update(next);

  /// 只有本次确实改值，且同步内部状态时没有被下一次更新取代，才继续写回或通知。
  bool _update(D next) {
    if (next == _value) return false;
    final revision = ++_revision;
    final previous = _value;
    setState(() => _value = next);
    didChangeValue(previous);
    return _revision == revision;
  }

  void _handleModel() {
    final next = widget.modelValue!.value;
    if (_update(next)) notifyChanged(next);
  }

  @override
  void initState() {
    // 先确定当前值：混入的基类可能在 initState 里就读取它，例如编辑内核按当前值建文档。
    _value = initialValue;
    widget.modelValue?.addListener(_handleModel);
    super.initState();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    final model = widget.modelValue;
    if (identical(model, oldWidget.modelValue)) {
      if (model != null || widget.value == oldWidget.value) return;
    } else {
      oldWidget.modelValue?.removeListener(_handleModel);
      model?.addListener(_handleModel);
    }
    if (model != null) return receiveValue(model.value);
    if (widget.value case final value?) {
      receiveValue(value);
    } else if (oldWidget.value != null && null is D) {
      // 可空字段清空时不能残留上一次的选择。非空字段解除受控后沿用最后的值。
      receiveValue(null as D);
    }
  }

  @override
  void dispose() {
    widget.modelValue?.removeListener(_handleModel);
    super.dispose();
  }
}
