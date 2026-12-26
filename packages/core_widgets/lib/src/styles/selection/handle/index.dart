import 'dart:math' as math;

import '../../../../flutter_widgets.dart';

part 'android.dart';
part 'ios.dart';

/// 句柄相对文字的物理方向。选区宿主负责按文本书写方向映射起点和终点。
enum SelectionHandleDirection {
  /// 左侧句柄。
  left,

  /// 选区折叠成光标时的居中句柄。
  center,

  /// 右侧句柄。
  right,
}

/// 句柄图形、尺寸和锚点。锚点是句柄局部坐标中与文本端点底部重合的位置，不含触摸热区。
typedef SelectionHandleSpec = ({Widget child, Size size, Offset anchor});

/// 选区和独立句柄共用的绘制与定位规则。
@immutable
abstract class SelectionHandleStyle {
  /// 供自定义句柄样式继承。
  const SelectionHandleStyle();

  /// Android 和 Fuchsia 的水滴形句柄。
  const factory SelectionHandleStyle.android() = _AndroidStyle;

  /// iOS 的圆点和竖杆；光标折叠时仍使用居中水滴。
  const factory SelectionHandleStyle.ios() = _IosStyle;

  /// 按方向、颜色和行高构建句柄。返回 null 可隐藏特定方向的句柄。
  SelectionHandleSpec? build(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  });
}
