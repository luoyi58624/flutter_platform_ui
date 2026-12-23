import 'package:flutter/painting.dart' as flutter show BorderSide, BoxShadow;

import '../../commons/platform.dart' show PlatformFamily;
import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, Style;

part 'magnifier_android.dart';
part 'magnifier_ios.dart';

/// 放大镜的尺寸和绘制方式。同一份样式可由独立放大镜和选区复用。
@immutable
abstract class MagnifierStyle {
  const MagnifierStyle();

  /// 镜框尺寸。选区在绘制前用它计算镜框位置、屏幕边界及句柄遮挡。
  Size get size;

  /// 在 [size] 范围内绘制镜框。采样偏移以镜框中心为原点，透明度范围为 0 到 1。
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity});
}

/// 可直接用于图片预览。采样点由父级声明，或用 GlobalKey 在局部更新。
class Magnifier extends StatefulWidget {
  const Magnifier({super.key, this.focalPointOffset = Offset.zero, this.opacity = 1, this.style})
    : assert(opacity >= 0 && opacity <= 1);

  /// 移动端预设使用对应平台的镜框，桌面端默认不显示。
  static MagnifierStyle? get defaultStyle => switch (PlatformFamily.current) {
    .ios => const IosMagnifierStyle(),
    .android => const AndroidMagnifierStyle(),
    .desktop => null,
  };

  /// 采样点相对镜框中心的偏移。
  final Offset focalPointOffset;

  /// 镜框及采样内容的整体透明度。
  final double opacity;

  /// 覆盖组件预设的放大镜样式，未指定时读取最近的 [ComponentProvider]。
  final MagnifierStyle? style;

  @override
  MagnifierState createState() => MagnifierState();
}

/// 控制独立放大镜的采样位置，不需要重建父组件。
class MagnifierState extends State<Magnifier> {
  Offset? _offset;

  /// 当前实际使用的采样偏移。
  Offset get focalPointOffset => _offset ?? widget.focalPointOffset;

  /// 更新采样点；父级传入新的 [Magnifier.focalPointOffset] 后重新使用声明值。
  void sampleAt(Offset offset) {
    if (offset != focalPointOffset) setState(() => _offset = offset);
  }

  @override
  void didUpdateWidget(Magnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focalPointOffset != widget.focalPointOffset) _offset = null;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? ComponentProvider.of(context).magnifierStyle;
    if (style == null) return const SizedBox.shrink();
    return SizedBox.fromSize(
      size: style.size,
      child: style.build(context, focalPointOffset: focalPointOffset, opacity: widget.opacity),
    );
  }
}
