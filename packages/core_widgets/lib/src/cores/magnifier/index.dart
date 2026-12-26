import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../../flutter_widgets.dart';
import '../component/provider.dart' show ComponentProvider;
import 'style.dart' show MagnifierStyle;

export 'style.dart' show MagnifierStyle;

/// 可直接用于图片预览。采样点由父级声明，或用 GlobalKey 在局部更新。
class Magnifier extends StatefulWidget {
  const Magnifier({super.key, this.focalPointOffset = Offset.zero, this.opacity = 1, this.style})
    : assert(opacity >= 0 && opacity <= 1);

  /// 移动端预设使用对应平台的镜框，桌面端默认不显示。
  static MagnifierStyle? get defaultStyle => switch (defaultTargetPlatform) {
    .iOS => const MagnifierStyle.ios(),
    .android || .fuchsia => const MagnifierStyle.android(),
    .windows || .macOS || .linux => null,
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
