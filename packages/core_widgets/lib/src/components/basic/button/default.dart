import 'package:core_widgets/base_widgets.dart' show ButtonState, ThemeType, TokenExt, white, black;
import 'package:core_widgets/cores.dart' show StyleContext;
import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Border, Style;

class DefaultButtonState extends ButtonState {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final vars = StyleContext(context);
    final accent = vars.getVar<Color>(widget.type ?? ThemeType.primary);
    if (accent == null) return base;
    final filled = widget.selected == true || widget.variant == .flat || widget.variant == .base && widget.type != null;
    final bg = widget.style?.bgColor ?? (filled ? accent : (widget.variant == .base ? base.bgColor : null));
    return base.copyWith(
      bgColor: bg,
      color: bg == null ? accent : (bg.isDark ? white : black),
      border: widget.variant == .outline ? Border.all(borderColor: accent) : null,
      cursor: SystemMouseCursors.click,
      onHover: Style(bgColor: (bg ?? vars.currentBgColor).deepen(5)),
      onTap: Style(bgColor: (bg ?? vars.currentBgColor).deepen(12)),
      onFocusVisible: Style(outline: .new(outlineColor: accent, outlineWidth: 2, outlineOffset: 2)),
      onDisabled: Style(opacity: .45, cursor: widget.loading ? SystemMouseCursors.wait : SystemMouseCursors.forbidden),
    );
  }
}
