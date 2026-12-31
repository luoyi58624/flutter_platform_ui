import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../app/index.dart' show Components, Tokens;
import '../../foundation/toggle/toggle.dart';
import '../form/index.dart' show FormModelValueMixin;
import 'radio_group.dart' show RadioGroup, RadioGroupScope;

part 'state.dart';

/// 单选框。默认作为 [RadioGroup] 的一个选项，独立布尔值使用 [Radio.toggle]。
class Radio<T> extends ModelValue<Object?> {
  /// [value] 是选项的业务值；省略时用 [label]。选中时通知本项，整组变化由分组报告。
  const Radio({
    super.key,
    T? value,
    this.label,
    ValueChanged<T>? onChanged,
    this.disabled = false,
    this.semanticLabel,
    this.size,
    this.style,
    this.labelStyle,
    this.focusNode,
    this.itemBuilder,
    this.builder,
  }) : assert(value != null || (label != null && label is T), '组内选项必须提供 value 或 label'),
       assert(size == null || (size > 0 && size < double.infinity)),
       isToggle = false,
       grouped = true,
       toggleable = false,
       _onSelected = onChanged,
       _onChanged = null,
       super(value: value ?? label);

  /// 独立布尔值，不读取祖先分组。未指定值时可由 FormItem 接管。
  const Radio.toggle({
    super.key,
    bool? value,
    ValueNotifier<bool>? modelValue,
    this._onChanged,
    this.label,
    this.disabled = false,
    this.grouped = false,
    this.toggleable = true,
    this.semanticLabel,
    this.size,
    this.style,
    this.labelStyle,
    this.focusNode,
    this.itemBuilder,
    this.builder,
  }) : assert(size == null || (size > 0 && size < double.infinity)),
       isToggle = true,
       _onSelected = null,
       super(value: value, modelValue: modelValue);

  /// 是否使用独立布尔值。
  final bool isToggle;

  /// 选中结果由外部回传，例如表格的全选按钮。此时只请求切换，不提前写入本地值。
  final bool grouped;

  /// 禁止交互和聚焦。
  final bool disabled;

  /// 独立使用时是否允许再次点击取消选中；分组内由 RadioGroup.required 决定。
  final bool toggleable;

  /// 和标记共用点击、焦点和读屏区域的标签。
  final Object? label;

  /// 没有可见文字时的读屏名称。
  final String? semanticLabel;

  /// 标记尺寸，未指定时由平台决定。
  final double? size;

  /// 交互区域样式。
  final Style? style;

  /// 标签样式。
  final Style? labelStyle;

  /// 由调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 装饰已有交互节点，不要再创建一套点击或键盘操作。
  final Widget Function(Div item)? itemBuilder;

  /// 替换默认单选标记。
  final WidgetBuilder? builder;

  final ValueChanged<T>? _onSelected;
  final ValueChanged<bool>? _onChanged;

  @override
  ValueChanged<Object?>? get onChanged {
    final callback = _onChanged;
    return callback == null ? null : (next) => callback(next as bool);
  }

  @override
  // ignore: no_logic_in_create_state
  RadioState<T> createState() => Components.instance.createRadioState<T>();
}
