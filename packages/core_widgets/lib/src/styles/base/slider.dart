import 'package:core_widgets/flutter_widgets.dart' show BuildContext, Curve, Curves, Widget;

import '../../base_widgets/forms/slider/slider.dart' show Slider, SliderMark, SliderState;
import '../style/style.dart' show Style;

/// 为 [Slider] 提供外观。滑块的定位、拖动、焦点和读屏由组件处理。
typedef SliderBuilder = SliderStyle Function(BuildContext context, SliderState state);

/// 滑块的布局尺寸与可选绘制内容。轨道按从左到右构建，组件统一处理纵向和 RTL。
class const SliderStyle({
  /// 交互区域的样式，例如光标、禁用透明度。
  final Style? style,

  /// 轨道厚度、滑块直径和交互区域最小厚度，单位为逻辑像素。
  final double trackHeight = 4,
  final double thumbSize = 20,
  final double minHeight = 44,

  /// 定位和松手吸附的过渡时间；设为零则立即跟随数值。
  final Duration settleDuration = const Duration(milliseconds: 120),

  /// 定位和松手吸附的过渡曲线，不改变手势预览或提交值。
  final Curve settleCurve = Curves.easeOut,

  /// 从底到顶依次铺满轨道、缓冲段和选中段。区间模式只填充两端点之间。
  final Widget? rail,
  final Widget? buffer,
  final Widget? fill,

  /// 在大小为 [thumbSize] 的正方形内绘制端点。单值索引为 0。
  final Widget Function(BuildContext context, int index)? thumbBuilder,

  /// 绘制各刻度，selected 表示刻度是否落在选中段内。文字由 [SliderMark.label] 提供。
  final Widget Function(BuildContext context, SliderMark mark, bool selected)? markBuilder,

  /// 仅在需要显示浮层时调用，text 已格式化。以滑块中心为原点，自行设置偏移。
  final Widget Function(BuildContext context, int index, String text)? valueLabelBuilder,
}) {
  this : assert(trackHeight >= 0 && thumbSize >= 0 && minHeight >= 0);
}
