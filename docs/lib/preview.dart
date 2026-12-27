import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';

import 'examples/div/basic.dart';
import 'examples/div/breakpoint.dart';
import 'examples/div/button.dart';
import 'examples/div/choice.dart';
import 'examples/div/content.dart';
import 'examples/div/disabled.dart';
import 'examples/div/engines.dart';
import 'examples/div/live.dart';
import 'examples/div/overflow.dart';
import 'examples/div/paint.dart';
import 'examples/div/performance.dart';
import 'examples/div/position.dart';
import 'examples/div/progress.dart';
import 'examples/div/spacing.dart';
import 'examples/div/theme.dart';
import 'examples/div/transform.dart';
import 'examples/event/drag.dart';
import 'examples/event/hover.dart';
import 'examples/event/keyboard.dart';
import 'examples/event/propagation.dart';
import 'examples/event/relay.dart';
import 'examples/event/scale.dart';
import 'examples/event/tap.dart';
import 'examples/event/wheel.dart';
import 'examples/host.dart';

/// 窄屏等比例缩小，始终让三个矩形并排显示。
@Preview(name: '矩形、圆角与动画', group: 'Div', size: .new(640, 144))
Widget divBasic() => Center(
  child: FittedBox(fit: .scaleDown, child: rectangles),
);

/// 对比三种按钮的常态、悬停和按压效果。
@Preview(name: '实体按钮、边框按钮、文本按钮', group: 'Div', size: .new(640, 136))
Widget divButton() => const ButtonExample();

/// 保持宽高不变，调整文字的位置。
@Preview(name: '左对齐、居中、右对齐', group: 'Div', size: .new(640, 184))
Widget divPosition() => const PositionExample();

/// 对比边框内外的间距。
@Preview(name: '内边距和外边距', group: 'Div', size: .new(640, 184))
Widget divSpacing() => const SpacingExample();

/// 指定行数，省略放不下的文字。
@Preview(name: '长文省略', group: 'Div', size: .new(640, 226))
Widget divOverflow() => const OverflowExample();

/// 在一行文字中突出数字，或将它另起一行。
@Preview(name: '文字、混排和组件', group: 'Div', size: .new(640, 184))
Widget divContent() => const ContentExample();

/// 点击后更新数字。
@Preview(name: '签到计数', group: 'Div', size: .new(640, 128))
Widget divLive() => const LiveTextExample();

/// 按住时变淡，松手后切换关注状态。
@Preview(name: '关注与取消关注', group: 'Div', size: .new(640, 128))
Widget divChoice() => const ChoiceExample();

/// 对比按钮禁用前后的点击效果。
@Preview(name: '禁用购物袋按钮', group: 'Div', size: .new(640, 156))
Widget divDisabled() => const DisabledExample();

/// 切换同一张通行证的外观。
@Preview(name: '边框、渐变和阴影', group: 'Div', size: .new(640, 180))
Widget divPaint() => const PaintExample();

/// 只让卡片使用深色主题。
@Preview(name: '日间和夜间模式', group: 'Div', size: .new(640, 160))
Widget divTheme() => const ThemeExample();

/// 根据卡片宽度缩短路线说明。
@Preview(name: '根据宽度切换内容', group: 'Div', size: .new(640, 168))
Widget divBreakpoint() => const BreakpointExample();

/// 平滑改变进度条的宽度和颜色。
@Preview(name: '进度条动画', group: 'Div', size: .new(640, 132))
Widget divProgress() => const ProgressExample();

/// 对比绕中心和绕左边旋转。
@Preview(name: '旋转票根', group: 'Div', size: .new(640, 196))
Widget divTransform() => const TransformExample();

/// 同一个目标值分别交给 Flutter 和独立渲染节点。
@Preview(name: '独立解析和渲染', group: 'Div', size: .new(640, 156))
Widget divEngines() => const EnginesExample();

/// 打开后自动对照 Flutter 与 Div 的 100 行挂载耗时。
@Preview(name: '挂载性能：100 行', group: 'Div', size: .new(640, 224))
Widget divPerformance() => const PerformanceExample();

/// 预览使用现有 Flutter binding；外层 Div 只提供输入路径，点击由 RenderInputBox 接收。
@Preview(name: '点击查看坐标', group: 'EventEngin', size: .new(640, 148))
Widget eventHost() => const Div(
  event: .new(behavior: .deferToChild),
  child: HostExample(),
);

/// 显示点击、连击和长按的计数。
@Preview(name: '单击、双击与长按', group: 'EventEngin', size: .new(640, 160))
Widget eventTap() => const TapExample();

/// 跟随指针标出鼠标位置。
@Preview(name: '跟随鼠标', group: 'EventEngin', size: .new(640, 166))
Widget eventHover() => const HoverExample();

/// 比较内外层收到的点击次数。
@Preview(name: '按钮和卡片分别计数', group: 'EventEngin', size: .new(640, 196))
Widget eventPropagation() => const PropagationExample();

/// 用回车键、空格键和鼠标激活同一个按钮。
@Preview(name: '用键盘点击按钮', group: 'EventEngin', size: .new(640, 124))
Widget eventKeyboard() => const KeyboardExample();

/// 在画板内移动贴纸。
@Preview(name: '自由拖动', group: 'EventEngin', size: .new(640, 196))
Widget eventDrag() => const DragExample();

/// 同一笔位移由两层按需使用。
@Preview(name: '拖动接力', group: 'EventEngin', size: .new(640, 200))
Widget eventRelay() => const RelayExample();

/// 向上或向下滚动可以调整进度。
@Preview(name: '滚轮调节进度', group: 'EventEngin', size: .new(640, 164))
Widget eventWheel() => const WheelExample();

/// 双指改变标签大小和角度。
@Preview(name: '双指缩放与旋转', group: 'EventEngin', size: .new(640, 264))
Widget eventScale() => const ScaleExample();
