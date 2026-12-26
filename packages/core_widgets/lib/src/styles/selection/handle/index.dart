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

/// 按物理方向、颜色和所在行的高度构建句柄。返回 null 只隐藏当前方向的句柄。
typedef SelectionHandleBuilder = SelectionHandleSpec? Function(
  BuildContext context, {
  required SelectionHandleDirection direction,
  required Color color,
  required double stemLength,
});
