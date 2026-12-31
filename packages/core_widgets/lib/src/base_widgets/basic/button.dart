import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 无预设外观的按钮。直接使用 [Div] 的布局、内容和焦点机制。
///
/// 普通按钮在宽松约束下按内容布局；父级强制尺寸时，可用 [Center] 放松约束。
class Button extends Div {
  /// [onTap] 是 [Event.onTap] 的简写，两者同时提供时只调用后者。
  /// 使用常量参数和静态方法回调时，可写成 `const Button(onTap: save, child: '保存')`。
  const Button({
    super.key,
    super.style,
    super.event,
    this._onTap,
    super.disabled,
    this.block = false,
    super.autofocus,
    super.focusNode,
    this.semanticLabel,
    this.expanded,
    super.child,
  }) : super(selected: expanded ?? false);

  final EventHandler<TapEventDetails>? _onTap;

  /// 默认占满可用宽度。显式设置的 [Style.width] 优先。
  final bool block;

  /// 供读屏软件识别的操作名称，适用于没有文字的按钮。
  final String? semanticLabel;

  /// 控制折叠内容时的展开状态；普通按钮留空，不声明展开语义。
  final bool? expanded;

  static const _inlineLayout = Style(alignment: .center, widthFactor: 1, heightFactor: 1);
  static const _blockLayout = Style(width: '100%', alignment: .center, heightFactor: 1);

  static const _buttonConfig = EventConfig(keyboardActivation: .button);
  static final _enabledSemantics = wrapSemantics();
  static final _disabledSemantics = wrapSemantics(disabled: true);

  // const 声明只保存原始参数。按实例复用派生结果，避免重复合并样式或创建读屏回调。
  static final _caches = Expando<_ButtonCache>('Button');
  _ButtonCache get _cache => _caches[this] ??= _ButtonCache();

  /// 子类提供的默认外观。优先级低于调用方的 [style]，高于按钮的基础布局。
  @protected
  Style? get defaultStyle => null;

  @override
  Style get style {
    final layout = block ? _blockLayout : _inlineLayout;
    final defaults = defaultStyle;
    final custom = super.style;
    if (defaults == null && custom == null) return layout;
    return _cache.style ??= layout.merge(defaults?.merge(custom) ?? custom);
  }

  @override
  Event? get event {
    final original = super.event;
    if (original?.onTap == null && _onTap == null) return original;
    return _cache.event ??= wrapEvent(event: original, onTap: _onTap);
  }

  @override
  Semantics get semantics {
    final tap = super.event?.onTap ?? _onTap;
    if (semanticLabel == null && expanded == null && (disabled || tap == null)) {
      return disabled ? _disabledSemantics : _enabledSemantics;
    }
    return _cache.semantics ??= wrapSemantics(disabled: disabled, label: semanticLabel, expanded: expanded, onTap: tap);
  }

  /// 优先使用 [event] 中的点击回调。默认 Enter 首按、空格松开时激活，
  /// 可通过 [EventConfig.keyboardActivation] 覆盖，不影响自定义按键回调。
  static Event? wrapEvent({Event? event, EventHandler<TapEventDetails>? onTap}) {
    final tap = event?.onTap ?? onTap;
    if (tap == null) return event;
    if (event == null) return Event(config: _buttonConfig, onTap: tap);
    return event.copyWith(config: _buttonConfig.merge(event.config), onTap: tap);
  }

  /// 将同一个点击回调提供给读屏操作；禁用或未声明点击时不提供语义点击。
  static Semantics wrapSemantics({
    bool disabled = false,
    String? label,
    bool? expanded,
    EventHandler<TapEventDetails>? onTap,
  }) => Semantics(
    container: true,
    mergeDescendants: true,
    button: true,
    expanded: expanded,
    label: label,
    enabled: !disabled,
    onTap: disabled || onTap == null
        ? null
        : () => onTap(TapEventDetails(globalPosition: Offset.zero, localPosition: Offset.zero, tapCount: 1)),
  );
}

/// 只缓存不可变声明的派生值，不保存挂载状态或构建上下文。
class _ButtonCache {
  Style? style;
  Event? event;
  Semantics? semantics;
}
