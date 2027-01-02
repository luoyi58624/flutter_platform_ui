import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElMergeModel, ElModelGenerator;

import '../../app/index.dart' show ComponentVariant, Components, ThemeType, Tokens;

part 'state.dart';
part 'theme.dart';
part 'button.g.dart';

/// 按钮。应用选择实现，每个挂载位置有独立的 [ButtonState]。
class Button extends StatefulWidget {
  /// 使用当前平台的按钮外观，按字段合并 [style]。
  const Button({
    super.key,
    this.type,
    this.variant = .base,
    this.style,
    this.event,
    this.onTap,
    this.disabled = false,
    this.loading = false,
    this.selected,
    this.block = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.child,
  }) : _raw = false;

  /// 只提供按钮交互、焦点和读屏语义，不读取 [Tokens.button]，不附加平台反馈。
  ///
  /// [style] 和 [child] 直接交给同一个 [Div]。点击区域由父约束、内容和
  /// [style] 决定；需要铺满时指定宽度，键盘焦点提示可用 [Style.onFocusVisible]。
  const Button.raw({
    super.key,
    this.style,
    this.event,
    this.onTap,
    this.disabled = false,
    this.selected,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.child,
  }) : _raw = true,
       type = null,
       variant = .base,
       loading = false,
       block = false;

  final bool _raw;

  /// 语义色，未指定时使用平台默认配色。
  final ThemeType? type;

  /// 按钮的表现形式，由当前平台实现绘制。
  final ComponentVariant variant;

  /// 普通构造按字段覆盖预设，显式宽高解除对应的默认最小尺寸。[Button.raw] 直接使用此样式。
  final Style? style;

  /// 可覆盖键盘激活策略。显式的 [Event.onTap] 优先于 [onTap]。
  final Event? event;

  /// 指针、键盘和读屏共用的激活回调。
  final EventHandler<TapEventDetails>? onTap;

  /// 禁止交互和读屏激活，仍保留内容和名称。
  final bool disabled;

  /// 显示进度时保留内容测量和读屏名称，拒绝重复提交。
  final bool loading;

  /// 由调用方控制。null 是普通按钮，false 是可选但未选中。
  final bool? selected;

  /// 占满可用宽度，显式宽度优先。
  final bool block;

  /// 挂载时自动申请焦点。
  final bool autofocus;

  /// 外部焦点节点，由调用方释放。
  final FocusNode? focusNode;

  /// 没有可读文字时提供按钮的名称。
  final String? semanticLabel;

  /// 文字、图标或自定义内容。
  final Object? child;

  /// 由应用指定具体的 State，工厂每次均创建新实例。
  @override
  // ignore: no_logic_in_create_state
  ButtonState createState() => Components.instance.createButtonState();

  static const _buttonConfig = EventConfig(keyboardActivation: .button);

  /// 优先使用 [event] 中的点击回调。默认 Enter 首按、空格松开时激活，
  /// 可通过 [EventConfig.keyboardActivation] 覆盖，不影响自定义按键回调。
  static Event? wrapEvent({Event? event, EventHandler<TapEventDetails>? onTap}) {
    final tap = event?.onTap ?? onTap;
    if (tap == null) return event;
    if (event == null) return .new(config: _buttonConfig, onTap: tap);
    if (event.onTap != null && event.config?.keyboardActivation != null) return event;
    return event.copyWith(config: _buttonConfig.merge(event.config), onTap: tap);
  }

  /// 将同一个点击回调提供给读屏操作；禁用或未声明点击时不提供语义点击。
  static Semantics wrapSemantics({
    bool disabled = false,
    bool? selected,
    String? label,
    EventHandler<TapEventDetails>? onTap,
  }) => .new(
    container: true,
    mergeDescendants: true,
    button: true,
    selected: selected,
    label: label,
    enabled: !disabled,
    onTap: disabled || onTap == null
        ? null
        : () => onTap(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1)),
  );
}
