import 'package:android_ui/android_ui.dart';
import 'package:flutter/widgets.dart';

/// M2 对比模式的适配器。
///
/// 这里直接使用 `android_ui` 的真实 M2 波纹，目的是在同一个示例页上
/// 对比它和 `ripple.dart` 里的通用实现；通用模式不会走这个文件。
class M2Ripple extends StatelessWidget {
  const M2Ripple({
    super.key,
    required this.child,
    required this.color,
    required this.borderRadius,
    this.onTap,
    this.enabled = true,
    this.autofocus = false,
  });

  final Widget child;
  final Color color;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;
  final bool enabled;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final interactive = enabled && onTap != null;
    return Div(
      style: Style(
        color: color,
        borderRadius: borderRadius,
        cursor: !enabled
            ? SystemMouseCursors.forbidden
            : onTap != null
            ? SystemMouseCursors.click
            : MouseCursor.defer,
      ),
      event: interactive ? Event(onTap: (_) => onTap!.call()) : null,
      disabled: !enabled,
      autofocus: autofocus,
      child: child,
    ).withRipple(version: .m2);
  }
}
