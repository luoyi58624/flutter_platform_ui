import 'dart:async';

import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../../widgets/model_value.dart' show ModelValue;
import '../div/index.dart';
import '../form/index.dart' show FormModelValueMixin;
import 'toggle.dart';

/// 在开关内部绘制外观，选中状态通过 Div.of(context).isSelected 读取。
typedef SwitchBuilder = Widget Function(BuildContext context, bool loading);

/// 无预设外观的开关，支持表单绑定和异步确认。
class const Switch({
  super.key,
  super.value,
  super.modelValue,

  /// 禁止交互和聚焦。异步等待不等于禁用，等待时保留焦点。
  final bool disabled = false,

  /// 可选的外部焦点节点。
  final FocusNode? focusNode,

  /// 交互区域的样式，支持 [Style.onSelected] 等状态变体。
  final Style? style,

  /// 优先于组件预设的 switchBuilder，未提供时只绘制 [style]。
  final SwitchBuilder? builder,

  /// 装饰已配置交互和语义的开关，例如让波纹跟随滑块。
  /// 异步等待时语义 enabled 为 false，装饰器应跳过新的按压反馈。
  final Widget Function(Div item)? itemBuilder,

  /// 用户请求切换时接收目标值；返回 Future 时先加载，成功后才提交值。
  ///
  /// 同步返回时立即提交；抛出异常或 Future 失败时保留原值并报告错误。
  /// 外部模型改值仍会触发此回调，但不会延迟或回滚外部写入。
  final FutureOr<void> Function(bool)? _onChanged,
}) extends ModelValue<bool> {
  @override
  FutureOr<void> Function(bool)? get onChanged => _onChanged;

  @override
  State<Switch> createState() => _SwitchState();
}

class _SwitchState extends ToggleState<Switch> with FormModelValueMixin<Switch, bool> {
  int _pendingChanges = 0;
  int _valueRevision = 0;

  /// 异步回调尚未完成时保留焦点，暂不接受新的切换。
  bool get loading => _pendingChanges > 0;

  @override
  void toggle() {
    if (widget.disabled || loading) return;
    final next = !value;
    final revision = _valueRevision;
    final model = widget.modelValue;
    final form = formState;
    final prop = formProp;
    final bound = formBound;
    final formModel = form?.formData;

    // 等待期间若外部改值、换绑或禁用，旧请求不能覆盖新的状态。
    void commit() {
      if (!mounted || widget.disabled || revision != _valueRevision) {
        return;
      }
      if (!identical(model, widget.modelValue) ||
          !identical(form, formState) ||
          prop != formProp ||
          bound != formBound) {
        return;
      }
      if (!identical(formModel, formState?.formData)) return;
      commitValue(next);
    }

    final result = widget.onChanged?.call(next);
    if (result is Future<void>) {
      _trackChange(result, onSuccess: commit);
    } else {
      commit();
    }
  }

  @override
  void notifyChanged(bool next) {
    final result = widget.onChanged?.call(next);
    if (result is Future<void>) _trackChange(result);
  }

  void _trackChange(Future<void> result, {VoidCallback? onSuccess}) {
    // 外部模型也会触发通知；有多个异步回调时，全部结束后才能恢复激活。
    _pendingChanges++;
    if (mounted) setState(() {});
    unawaited(_waitForChange(result, onSuccess: onSuccess));
  }

  Future<void> _waitForChange(Future<void> result, {VoidCallback? onSuccess}) async {
    try {
      await result;
      onSuccess?.call();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'base_ui',
          context: ErrorDescription('while handling Switch.onChanged'),
        ),
      );
    } finally {
      _pendingChanges--;
      if (mounted) setState(() {});
    }
  }

  @override
  void didChangeValue(bool previous) {
    _valueRevision++;
    super.didChangeValue(previous);
  }

  @override
  void didUpdateWidget(covariant Switch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value ||
        !identical(widget.modelValue, oldWidget.modelValue) ||
        widget.disabled != oldWidget.disabled) {
      _valueRevision++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final builder = widget.builder ?? ComponentProvider.of(context).switchBuilder;
    final active = !widget.disabled && !loading;
    final item = buildToggle(
      focusNode: widget.focusNode,
      style: widget.style,
      disabled: widget.disabled,
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        toggled: value,
        enabled: active,
        onTap: active ? toggle : null,
      ),
      builder: builder == null ? null : (context) => builder(context, loading),
    );
    return widget.itemBuilder?.call(item) ?? item;
  }
}
