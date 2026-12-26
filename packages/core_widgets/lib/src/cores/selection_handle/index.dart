import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../../flutter_widgets.dart';
import '../../styles/selection/handle/index.dart' show SelectionHandleDirection, SelectionHandleStyle;
import '../component/provider.dart' show ComponentProvider;

export '../../styles/selection/handle/index.dart'
    show SelectionHandleDirection, SelectionHandleSpec, SelectionHandleStyle;

/// 独立显示选区句柄。只绘制图形，拖动和命中范围由宿主控制。
class SelectionHandle extends StatelessWidget {
  const SelectionHandle({
    super.key,
    this.direction = .center,
    this.color = const Color(0xff409eff),
    this.stemLength = 20,
    this.style,
  }) : assert(stemLength >= 0);

  /// 移动端默认使用平台样式，桌面端可显式指定 [style]。
  static SelectionHandleStyle? get defaultStyle => switch (defaultTargetPlatform) {
    .android || .fuchsia => const SelectionHandleStyle.android(),
    .iOS => const SelectionHandleStyle.ios(),
    .windows || .macOS || .linux => null,
  };

  /// 句柄的物理方向；默认显示光标下方的居中句柄。
  final SelectionHandleDirection direction;

  /// 句柄的绘制颜色。
  final Color color;

  /// 句柄杆长，通常等于所在文本的行高。
  final double stemLength;

  /// 覆盖最近 [ComponentProvider] 的句柄样式。
  final SelectionHandleStyle? style;

  @override
  Widget build(BuildContext context) {
    final appearance = style ?? ComponentProvider.of(context).selectionStyle.handleStyle;
    final visual = appearance?.build(context, direction: direction, color: color, stemLength: stemLength);
    if (visual == null) return const SizedBox.shrink();
    return SizedBox.fromSize(size: visual.size, child: visual.child);
  }
}
