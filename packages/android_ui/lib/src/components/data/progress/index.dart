import 'package:android_ui/src/core.dart';

/// Material 条形和圆环共享进度值与时钟，仅保留 M2/M3 的轨道色差异。
class AndroidProgressState extends ProgressState {
  @override
  Style buildDefaultStyle() {
    final local = super.buildDefaultStyle();
    if (widget.shape == .line) return const Style(height: 4, borderRadius: .all(.circular(2))).merge(local);
    return local.width == null && local.height == null ? local.copyWith(width: 40) : local;
  }

  @override
  double strokeWidth(double size) => widget.strokeWidth ?? 4;

  @override
  (Color, Color, Color) get colors {
    final vars = Div.of(context);
    final ink = widget.color ?? vars.primary;
    final m3 = context.useM3;
    return (
      ink,
      widget.trackColor ?? (m3 ? vars.secondaryContainer : ink.withValues(alpha: ink.a * .24)),
      widget.bufferColor ?? ink.withValues(alpha: ink.a * (m3 ? .54 : .36)),
    );
  }
}
