import 'package:core_widgets/base_widgets.dart' show IconButtonState, ThemeType, TokenExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/extensions.dart' show StyleTapExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../menus/popover/index.dart' show IosTooltip;
import '../../skin/glass.dart';
import '../../skin/index.dart';

/// iOS 18 的图标按下时淡化，iOS 26 使用圆形玻璃表面。
class IosIconButtonState extends IconButtonState with GlassSurface {
  @override
  bool get needsLens => !disabled && widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final accent = vars.getColor(widget.type ?? ThemeType.primary);
    final ink = skin.liquid && widget.type == null ? vars.textColor : accent;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final surface = Style(
      color: ink,
      iconColor: ink,
      cursor: SystemMouseCursors.click,
      onDisabled: const .new(opacity: .35, cursor: SystemMouseCursors.basic),
      onFocusVisible: .new(outline: .new(outlineColor: accent, outlineWidth: 2, outlineOffset: -2)),
    );
    if (!skin.liquid) {
      return surface
          .withTapFade(opacity: .4, duration: reduceMotion ? .zero : const .new(milliseconds: 180))
          .merge(base);
    }

    final glass = !disabled && skin.canUseGlass(context);
    final fill = glass ? vars.cardColor.withValues(alpha: vars.isDark ? .56 : .46) : vars.cardColor;
    final pressed = Color.alphaBlend(
      .new(vars.isDark ? 0x26ffffff : 0x18000000),
      widget.style?.bgColor ?? base.bgColor ?? fill,
    );
    final circle = surface.copyWith(
      bgColor: fill,
      backdropFilter: glass ? glassFilter : null,
      boxShadow: glass ? GlassSurface.reflections : null,
      onTap: Style(bgColor: pressed),
    );
    final feedback = reduceMotion
        ? circle
        : circle.withTapScale(scale: 1.04, duration: const .new(milliseconds: 175), curve: Curves.easeOutBack);
    return feedback.merge(base);
  }

  @override
  Widget buildTooltip(String message, Widget child) => IosTooltip(message: message, child: child);
}
