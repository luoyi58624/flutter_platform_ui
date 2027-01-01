import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../../app/index.dart' show Components, Tokens;
import '../../basic/button_group/button_group.dart';

part 'strip.dart';
part 'motion.dart';
part 'state.dart';

/// 页签和正文以唯一业务值关联；正文默认在首次访问时挂载并保留状态。
@immutable
class const TabItem<T>({
  /// 唯一业务值，重排时用于保留标题和正文身份。
  required final T value,

  /// 页签内容，支持文字、图标或自定义组件。
  required final Object label,

  /// 可选正文，仅显示标签栏时可省略。
  final Widget? child,

  /// 禁止用户激活，外部模型仍可选择此页。
  final bool disabled = false,

  /// 纯图标等自定义页签的读屏名称。
  final String? semanticLabel,

  /// 本页签的局部样式，高于共享外观。
  final Style? style,
});

/// 标题绘制所需的状态。progress 随拖动连续变化，selected 只代表实际选择。
typedef TabItemState<T> = ({TabItem<T> item, int index, bool selected, bool disabled, double progress});

/// 在标题栏上绘制一条共享指示器。[bounds] 是随选择或翻页进度插值的实际页签范围。
typedef TabIndicator = void Function(Canvas canvas, Rect bounds);

/// 手动激活的页签：方向键/Home/End 移焦，Enter/空格激活，支持窄屏滚动与 RTL。
///
/// 不隐式绑定表单。未传值时选择首个可用项；外部值不存在时只在界面回退到首个可用项，
/// 不回写模型或发出用户变化通知。正文按自然高度布局，可用 contentStyle 限定视口高度。
class const Tabs<T>({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 按阅读顺序排列，value 必须唯一。
  required final List<TabItem<T>> tabs,

  /// 由创建者持有。和外部 PageView 共用时，页标题与页面按下标对应。
  final PageDriver? controller,

  /// 激活时尽量把标题滚到中间，默认只在靠近边缘时滚动。
  final bool centerActive = false,

  /// 余量对齐方式，跟随文字方向。
  final AlignmentDirectional alignment = .centerStart,

  /// 在实际页签范围内绘制指示器，不接管手势。
  final TabIndicator? indicator,

  /// 点击切换的时长，拖动时直接跟手。
  final Duration animationDuration = const .new(milliseconds: 280),

  /// 标题和正文共用的外层容器。
  final Style? style,

  /// 单项公共样式。minWidth、maxWidth 和 minHeight 同时参与等分和溢出计算。
  final Style? tabStyle,

  /// 正文槽样式。
  final Style? contentStyle,

  /// 宽度够用时等分，false 按内容排布。省略时遵循当前平台。
  final bool? equalWidth,

  /// 隐藏已访问的正文时保留其状态并暂停动画。
  final bool keepAlive = true,

  /// 禁用用户切换，不清除当前内容。
  final bool disabled = false,

  /// 首次展示时聚焦当前可用页签。
  final bool autofocus = false,
}) extends ModelValue<T?> {
  @override
  // ignore: no_logic_in_create_state
  TabsState<T> createState() => Components.instance.createTabsState<T>();
}
