import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElMergeModel, ElModelGenerator;

part 'button.g.dart';

/// [Button] 和按钮组可通过上层的 [Tokens.button] 指定预设。
@ElModelGenerator.copy()
@immutable
class ButtonThemeData with _$ButtonThemeData {
  const ButtonThemeData({
    this.height,
    this.blockHeight,
    this.rounded,
    this.fontSize,
    this.iconSize,
    this.bgColor,
    this.borderWidth,
    this.borderColor,
  });

  /// 块级按钮和铺满的按钮组优先使用 [blockHeight]。
  double? heightFor({required bool block}) => block ? blockHeight ?? height : height;

  /// 普通按钮的最小高度。传入按钮实例样式时不再使用此预设。
  final double? height;

  /// 块级按钮的最小高度，省略时使用 [height]。
  final double? blockHeight;

  /// 按钮圆角半径，0 表示直角。
  final double? rounded;

  /// 按钮文字大小。
  final double? fontSize;

  /// 按钮内容继承的图标尺寸。
  final double? iconSize;

  /// 预设背景色。预设中未指定时不填充背景。
  final Color? bgColor;

  /// 描边宽度。只指定颜色时默认为 1，设为 0 关闭描边。
  final double? borderWidth;

  /// 描边颜色。品牌的描边按钮可在未指定时跟随前景色。
  final Color? borderColor;

  /// 基础按钮的统一描边。没有配置边框时不创建装饰。
  Border? get border {
    final width = borderWidth ?? (borderColor == null ? 0.0 : 1.0);
    return width > 0 ? .all(borderWidth: width, borderColor: borderColor) : null;
  }
}

/// 自带简易外观的按钮。直接使用 [Div] 的布局、内容和焦点机制。
///
/// 普通按钮在宽松约束下按内容布局；父级强制尺寸时，可用 [Center] 放松约束。
/// [style] 整份替换预设和默认外观，传入空的 [Style] 即可只保留布局与交互。
/// [style] 和 [event] 保留调用方的声明，布局、键盘激活和读屏语义由 [ButtonElement] 提供。
class Button extends Div {
  /// [onTap] 是 [Event.onTap] 的简写，两者同时提供时只调用后者。
  /// 使用常量参数和静态方法回调时，可写成 `const Button(onTap: save, child: '保存')`。
  const Button({
    super.key,
    super.style,
    super.event,
    this.onTap,
    super.disabled,
    this.block = false,
    this.inheritTheme = true,
    super.autofocus,
    super.focusNode,
    this.semanticLabel,
    this.expanded,
    super.child,
  }) : super(selected: expanded ?? false);

  /// 点击简写；显式 [Event.onTap] 优先。
  final EventHandler<TapEventDetails>? onTap;

  /// 默认占满可用宽度。显式设置的 [Style.width] 优先。
  final bool block;

  /// 是否读取 [Tokens.button]。仅复用按钮交互或已自行解析主题时设为 false。
  final bool inheritTheme;

  /// 供读屏软件识别的操作名称，适用于没有文字的按钮。
  final String? semanticLabel;

  /// 控制折叠内容时的展开状态；普通按钮留空，不声明展开语义。
  final bool? expanded;

  static const _buttonConfig = EventConfig(keyboardActivation: .button);

  /// 没有实例样式和上层预设时使用。子类可以直接替换，不与 [style] 合并。
  @protected
  Style? get defaultStyle => const .new(
    minHeight: 36,
    padding: .symmetric(horizontal: 14, vertical: 8),
    alignment: .center,
    widthFactor: 1,
    heightFactor: 1,
    borderRadius: .all(.circular(7)),
    bgColor: .new(0xff2861dd),
    color: .new(0xffffffff),
    fontWeight: .w500,
    iconColor: .new(0xffffffff),
    iconSize: 18,
    cursor: SystemMouseCursors.click,
    userSelect: .none,
    onHover: .new(bgColor: .new(0xff2055c7)),
    onTap: .new(bgColor: .new(0xff1845a6)),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
  );

  @override
  ButtonElement createElement() => ButtonElement(this);

  /// 优先使用 [event] 中的点击回调。默认 Enter 首按、空格松开时激活，
  /// 可通过 [EventConfig.keyboardActivation] 覆盖，不影响自定义按键回调。
  static Event? wrapEvent({Event? event, EventHandler<TapEventDetails>? onTap}) {
    final tap = event?.onTap ?? onTap;
    if (tap == null) return event;
    if (event == null) return Event(config: _buttonConfig, onTap: tap);
    if (event.onTap != null && event.config?.keyboardActivation != null) return event;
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

/// 在原 Div 节点派生按钮布局、事件和读屏配置，不增加包装层。
class ButtonElement extends DivElement {
  /// 由 [Button.createElement] 创建。
  ButtonElement(Button button) : super(button) {
    _bind(button);
  }

  static final _enabledSemantics = Button.wrapSemantics();
  static final _disabledSemantics = Button.wrapSemantics(disabled: true);

  @override
  Button get widget => super.widget as Button;

  Event? _event;
  late Semantics _semantics;

  @override
  Event? get widgetEvent => _event;

  @override
  Semantics get widgetSemantics => _semantics;

  /// 仅在按钮声明更换时绑定。读屏使用同一个点击入口，主题变化不重建回调。
  void _bind(Button button) {
    _event = Button.wrapEvent(event: button.event, onTap: button.onTap);
    final tap = _event?.onTap;
    if (button.semanticLabel == null && button.expanded == null && (button.disabled || tap == null)) {
      _semantics = button.disabled ? _disabledSemantics : _enabledSemantics;
      return;
    }
    _semantics = Button.wrapSemantics(
      disabled: button.disabled,
      label: button.semanticLabel,
      expanded: button.expanded,
      onTap: tap,
    );
  }

  @override
  void update(covariant Button newWidget) {
    _bind(newWidget);
    super.update(newWidget);
  }

  /// 显式样式不订阅预设，也不补默认背景、内边距或状态变体。只保留按钮本身的布局规则。
  @override
  Style get widgetStyle {
    final button = widget;
    final style = button.style ?? _preset ?? button.defaultStyle ?? const Style();
    if (!button.block && style.alignment != null && style.widthFactor != null && style.heightFactor != null) {
      return style;
    }
    return style.copyWith(
      alignment: style.alignment ?? Alignment.center,
      width: style.width ?? (button.block ? '100%' : null),
      widthFactor: style.widthFactor ?? (button.block ? null : 1.0),
      heightFactor: style.heightFactor ?? 1.0,
    );
  }

  /// 预设只在未指定实例样式时读取，按钮自身的变量仍可传给后代。
  Style? get _preset {
    if (!widget.inheritTheme) return null;
    final theme = StyleContext(this).getVar<ButtonThemeData>(Tokens.button);
    if (theme == null) return null;
    return .new(
      minHeight: theme.heightFor(block: widget.block),
      borderRadius: theme.rounded == null ? null : .circular(theme.rounded!),
      fontSize: theme.fontSize,
      iconSize: theme.iconSize,
      bgColor: theme.bgColor,
      border: theme.border,
    );
  }
}
