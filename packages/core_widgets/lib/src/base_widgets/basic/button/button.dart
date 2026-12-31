import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElMergeModel, ElModelGenerator;

part 'button.g.dart';
part 'style.dart';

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

/// 组件库可在 [Components] 子类上实现此接口，替换按钮的交互或内容。
///
/// 接口跟随按钮放在基础组件层，内核无需依赖具体控件。
abstract interface class ButtonFactory {
  /// 接收完整声明，只在挂载新节点时调用。后续声明由 [ButtonElement.update] 同步。
  ButtonElement createButtonElement(Button button);
}

/// 自带简易外观的按钮。直接使用 [Div] 的布局、内容和焦点机制。
///
/// 普通按钮在宽松约束下按内容布局；父级强制尺寸时，可用 [Center] 放松约束。
/// [style] 整份替换预设和默认外观，传入空的 [Style] 即可只保留布局与交互。
/// [style] 和 [event] 保留调用方的声明，布局、键盘激活和读屏语义由 [ButtonElement] 提供。
/// 子内容声明的读屏状态会合并到按钮节点，具体状态由调用方管理。
class Button extends Div {
  /// [onTap] 是 [Event.onTap] 的简写，两者同时提供时只调用后者。
  /// 使用常量参数和静态方法回调时，可写成 `const Button(onTap: save, child: '保存')`。
  ///
  /// [selected] 由调用方控制，驱动 [Style.onSelected] 并向读屏软件声明选中状态。
  /// 普通按钮省略此参数；显式传入 false 表示可选但未选中。点击不会自动切换状态。
  const Button({
    super.key,
    super.style,
    super.event,
    this.onTap,
    super.disabled,
    bool? selected,
    this.block = false,
    super.autofocus,
    super.focusNode,
    this.semanticLabel,
    super.child,
  }) : _semanticSelected = selected,
       super(selected: selected ?? false);

  /// 点击简写；显式 [Event.onTap] 优先。
  final EventHandler<TapEventDetails>? onTap;

  /// 默认占满可用宽度。显式设置的 [Style.width] 优先。
  final bool block;

  /// 供读屏软件识别的操作名称，适用于没有文字的按钮。
  final String? semanticLabel;

  // Div 的样式状态只有两种，读屏还需要区分普通按钮与未选中的按钮。
  final bool? _semanticSelected;

  static const _buttonConfig = EventConfig(keyboardActivation: .button);

  /// 子类可提供自己的按钮外观；不提供时才使用私有的基础样式。
  @protected
  Style? get defaultStyle => null;

  /// 保留原始声明，由应用实现选择节点类型。更新时复用同一个节点。
  @override
  ButtonElement createElement() => switch (Components.instance) {
    ButtonFactory factory => factory.createButtonElement(this),
    _ => .new(this),
  };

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
    if (button.semanticLabel == null && button._semanticSelected == null && (button.disabled || tap == null)) {
      _semantics = button.disabled ? _disabledSemantics : _enabledSemantics;
      return;
    }
    _semantics = Button.wrapSemantics(
      disabled: button.disabled,
      selected: button._semanticSelected,
      label: button.semanticLabel,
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
    final style = button.style ?? _preset ?? button.defaultStyle ?? _defaultStyle;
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
}
