import 'package:core_widgets/flutter_widgets.dart' show BuildContext, Widget;

import '../../components/forms/slider/slider.dart' show Slider, SliderMark, SliderState;
import '../style/style.dart' show Style;

/// 为 [Slider] 提供外观。滑块的定位、拖动、焦点和读屏由组件处理。
typedef SliderBuilder = SliderStyle Function(BuildContext context, SliderState state);

/// 滑块各绘制层与端点占位。轨道按从左到右构建，组件统一处理纵向和 RTL。
class const SliderStyle({
  /// 交互区域的样式，例如光标、禁用透明度。
  final Style? style,

  /// 端点占位和命中区域的边长。未指定时普通构造沿用主题，Raw 构造使用 20。
  final double? thumbSize,

  /// 从底到顶依次铺满轨道、缓冲段和选中段。区间模式只填充两端点之间。
  final Widget? rail,
  final Widget? buffer,
  final Widget? fill,

  /// 在大小为 [thumbSize] 的正方形内绘制端点。单值索引为 0。
  final Widget Function(BuildContext context, int index)? thumbBuilder,

  /// 绘制各刻度，selected 表示刻度是否落在选中段内。
  /// 普通构造自动排版 [SliderMark.label]，Raw 构造只将其传入这里，不额外显示文字。
  final Widget Function(BuildContext context, SliderMark mark, bool selected)? markBuilder,

  /// 仅在需要显示浮层时调用，text 已格式化。以滑块中心为原点，自行设置偏移。
  final Widget Function(BuildContext context, int index, String text)? valueLabelBuilder,
}) {
  this : assert(thumbSize == null || thumbSize >= 0 && thumbSize < double.infinity);
}
