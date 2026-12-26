import 'package:core_widgets/base_widgets.dart' as base show Button;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// Material 2 按钮。沿用基础按钮的事件、禁用、键盘和语义，不叠加第二套手势。
class Button extends base.Button {
  /// 使用 Material 默认外观，显式传入的 [style] 优先。
  const Button({
    super.key,
    super.style,
    super.event,
    super.onTap,
    super.disabled,
    super.block,
    super.autofocus,
    super.focusNode,
    super.semanticLabel,
    super.child,
  });

  @override
  Style get defaultStyle => _default;

  /// 复用基础按钮的键盘和点击处理。
  static const wrapEvent = base.Button.wrapEvent;

  /// 将同一动作同步给读屏服务。
  static const wrapSemantics = base.Button.wrapSemantics;

  static const _default = Style(
    minHeight: 36,
    padding: EdgeInsets.symmetric(horizontal: 16),
    borderRadius: BorderRadius.all(Radius.circular(4)),
    cursor: SystemMouseCursors.click,
    onHover: Style(bgColor: Color(0x10000000)),
    // 点击后仍会持焦，焦点提示不能覆盖按钮的常态、悬停或按压背景。
    onFocusVisible: Style(border: Border.all(borderColor: Color(0xff3f51b5), borderWidth: 2)),
    onTap: Style(bgColor: Color(0x22000000)),
    onDisabled: Style(opacity: .38),
  );
}
