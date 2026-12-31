import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show EventConfig;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElFieldGenerator, ElMergeModel, ElModelGenerator;

import '../../app/index.dart' show Components, Tokens;
import '../form/index.dart' show FormModelValueMixin;

part 'state.dart';
part 'group.dart';
part 'theme.dart';
part 'radio.g.dart';

/// 单选框。组内由 [RadioGroup] 管理选中值，独立布尔值使用 [Radio.toggle]。
class Radio<T> extends ModelValue<bool> {
  /// [value] 是组选项的业务值，与显示的 [label] 无关。改选和取消由分组通知。
  const Radio({
    super.key,
    required T value,
    this.label,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.builder,
  }) : assert(value != null),
       _option = value,
       toggleable = false,
       super(value: false);

  /// 不读取祖先分组。未传 [value] 和 [modelValue] 时可由表单接管。
  const Radio.toggle({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.label,
    this.disabled = false,
    this.toggleable = true,
    this.focusNode,
    this.style,
    this.builder,
  }) : _option = null;

  // 分组只用业务值，不让单个选项再次绑定表单字段。
  final T? _option;

  /// 标签与圆点共用热区，支持文字或自定义内容。
  final Object? label;

  /// 禁用只阻止交互，不改变选中状态。
  final bool disabled;

  /// 独立时能否再次点击取消；组内由 [RadioGroup.required] 决定。
  final bool toggleable;

  /// 不传时使用交互节点自己的焦点，传入时由调用方释放。
  final FocusNode? focusNode;

  /// 按字段覆盖 [RadioThemeData.style]，作用于整项的热区和文字。
  final Style? style;

  /// 只替换圆点，不接管交互。用 [Div.of] 读取当前选中态。
  final WidgetBuilder? builder;

  @override
  // ignore: no_logic_in_create_state
  RadioState<T> createState() => Components.instance.createRadioState<T>();
}
