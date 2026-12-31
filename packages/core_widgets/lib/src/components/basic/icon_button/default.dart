import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/theme.dart' show TokenExt;
import 'icon_button.dart';

/// 默认图标按钮使用透明底，悬停和按下反馈跟随图标颜色。
class DefaultIconButtonState extends IconButtonState {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final vars = StyleContext(context);
    final type = widget.type;
    final color = type == null ? null : vars.getColor(type);
    final ink = widget.style?.iconColor ?? base.iconColor ?? color ?? vars.iconColor;
    return Style(
      color: color,
      iconColor: color,
      onHover: .new(bgColor: ink.withValues(alpha: .06)),
      onTap: .new(bgColor: ink.withValues(alpha: .12)),
      onFocusVisible: .new(outline: .new(outlineColor: ink, outlineWidth: 2, outlineOffset: 2)),
      onDisabled: const .new(opacity: .36, cursor: SystemMouseCursors.forbidden),
      transition: const [.all(.new(milliseconds: 150))],
    ).merge(base);
  }
}
