import '../../official_widgets.dart';
import '../div/index.dart';

/// 无预设外观的按钮。直接使用 [Div] 的布局、内容和焦点机制。
///
/// 普通按钮在宽松约束下按内容布局；父级强制尺寸时，可用 [Center] 放松约束。
class Button extends Div {
  /// [onTap] 是 [Event.onTap] 的简写，两者同时提供时只调用后者。
  Button({
    super.key,
    Style? style,
    Event? event,
    EventHandler<TapEventDetails>? onTap,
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

  /// 默认占满可用宽度。显式设置的 [Style.width] 优先。
  final bool block;

  /// 供读屏软件识别的操作名称，适用于没有文字的按钮。
  final String? semanticLabel;

  static const _inlineLayout = Style(alignment: .center, widthFactor: 1, heightFactor: 1);
  static const _blockLayout = Style(width: '100%', alignment: .center, heightFactor: 1);

  static const _buttonConfig = EventConfig(keyboardActivation: .button);

  /// 优先使用 [event] 中的点击回调。默认 Enter 首按、空格松开时激活，
  /// 可通过 [EventConfig.keyboardActivation] 覆盖，不影响自定义按键回调。
  static Event? wrapEvent({Event? event, EventHandler<TapEventDetails>? onTap}) {
    final tap = event?.onTap ?? onTap;
    if (tap == null) return event;
    if (event == null) return Event(config: _buttonConfig, onTap: tap);
    return event.copyWith(config: _buttonConfig.merge(event.config), onTap: tap);
  }

  /// 将同一个点击回调提供给读屏操作；禁用或未声明点击时不提供语义点击。
  /// 卡片等包含独立控件的操作区域可设置 [mergeDescendants] 为 false。
  static Semantics wrapSemantics({
    bool disabled = false,
    String? label,
    EventHandler<TapEventDetails>? onTap,
    bool mergeDescendants = true,
  }) => Semantics(
    container: true,
    mergeDescendants: mergeDescendants,
    explicitChildNodes: !mergeDescendants,
    button: true,
    label: label,
    enabled: !disabled,
    onTap: disabled || onTap == null
        ? null
        : () => onTap(TapEventDetails(globalPosition: Offset.zero, localPosition: Offset.zero, tapCount: 1)),
  );
}
