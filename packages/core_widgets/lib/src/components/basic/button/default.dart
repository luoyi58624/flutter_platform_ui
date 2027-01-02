import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

class DefaultButtonState extends ButtonState {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final vars = StyleContext(context);

    Style style;
    switch (widget.variant) {
      case .base || .flat:
        final bgColor = widget.type == null ? themeData.bgColor : vars.getColor(widget.type!);
        final textColor = bgColor!.resolveTextColor(context);
        style = Style(
          bgColor: bgColor,
          color: textColor,
          onTap: .new(bgColor: bgColor.deepenFromPlatform(context, 16)),
        );
      case .outline:
        final borderColor = widget.type == null ? themeData.borderColor : vars.getColor(widget.type!);
        final textColor = widget.type == null ? null : vars.getColor(widget.type!);
        style = Style(
          bgColor: transparent,
          color: textColor,
          border: .all(borderColor: borderColor, borderWidth: themeData.borderWidth),
          onTap: .new(bgColor: borderColor?.withValues(alpha: 0.1)),
        );
      case .text:
        final textColor = widget.type == null ? vars.currentColor : vars.getColor(widget.type!);
        style = Style(
          bgColor: transparent,
          color: textColor,
          onTap: .new(bgColor: textColor.withValues(alpha: 0.1)),
        );
    }
    return base
        .merge(style)
        .copyWith(
          transition: [TransitionStyle.all(Duration(milliseconds: 150))],
          onDisabled: Style(opacity: 0.36, cursor: SystemMouseCursors.forbidden),
        );
  }
}
