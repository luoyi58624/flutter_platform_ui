import '../../official_widgets.dart';
import '../div/index.dart';

/// 无预设外观的按钮。直接使用 [ElView] 的布局、内容和焦点机制。
///
/// 普通按钮在宽松约束下按内容布局；父级强制尺寸时，可用 [Center] 放松约束。
class Button extends ElView {
  /// [onTap] 是 [ElEvent.onTap] 的简写，两者同时提供时只调用后者。
  Button({
    super.key,
    ElStyle? style,
    ElEvent? event,
    ElEventHandler<ElTapEventDetails>? onTap,
    super.disabled,
    this.block = false,
    super.autofocus,
    super.focusNode,
    this.semanticLabel,
    super.child,
  }) : super(
         style: (block ? _blockLayout : _inlineLayout).merge(style),
         event: wrapEvent(event: event, onTap: onTap),
         semantics: wrapSemantics(disabled: disabled, label: semanticLabel, onTap: event?.onTap ?? onTap),
       );

  /// 默认占满可用宽度。显式设置的 [ElStyle.width] 优先。
  final bool block;

  /// 供读屏软件识别的操作名称，适用于没有文字的按钮。
  final String? semanticLabel;

  static const _inlineLayout = ElStyle(alignment: .center, widthFactor: 1, heightFactor: 1, userSelect: .none);
  static const _blockLayout = ElStyle(width: '100%', alignment: .center, heightFactor: 1, userSelect: .none);

  static const _buttonConfig = ElEventConfig(keyboardActivation: .button);

  /// 优先使用 [event] 中的点击回调。默认 Enter 首按、空格松开时激活，
  /// 可通过 [ElEventConfig.keyboardActivation] 覆盖，不影响自定义按键回调。
  static ElEvent? wrapEvent({ElEvent? event, ElEventHandler<ElTapEventDetails>? onTap}) {
    final tap = event?.onTap ?? onTap;
    if (tap == null) return event;
    if (event == null) return ElEvent(config: _buttonConfig, onTap: tap);
    return event.copyWith(config: _buttonConfig.merge(event.config), onTap: tap);
  }

  /// 将同一个点击回调提供给读屏操作；禁用或未声明点击时不提供语义点击。
  static ElSemantics wrapSemantics({bool disabled = false, String? label, ElEventHandler<ElTapEventDetails>? onTap}) =>
      ElSemantics(
        container: true,
        mergeDescendants: true,
        button: true,
        label: label,
        enabled: !disabled,
        onTap: disabled || onTap == null
            ? null
            : () => onTap(ElTapEventDetails(globalPosition: Offset.zero, localPosition: Offset.zero, tapCount: 1)),
      );
}
