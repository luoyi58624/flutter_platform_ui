import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widget_previews.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'examples/div/basic.dart';
import 'examples/div/breakpoint.dart';
import 'examples/div/button.dart';
import 'examples/div/choice.dart';
import 'examples/div/content.dart';
import 'examples/div/disabled.dart';
import 'examples/div/element.dart';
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
import 'examples/material2_ui/buttons.dart';
import 'examples/material2_ui/choices.dart';
import 'examples/material2_ui/feedback.dart';
import 'examples/material2_ui/form.dart';
import 'examples/material2_ui/menus.dart';
import 'examples/material2_ui/navigation.dart';
import 'examples/material2_ui/overlays.dart';
import 'examples/material2_ui/picker.dart';
import 'examples/material2_ui/progress.dart';
import 'examples/material2_ui/schedule.dart';
import 'examples/material2_ui/select.dart';
import 'examples/material2_ui/settings.dart';
import 'examples/material2_ui/start.dart';
import 'examples/material2_ui/table.dart';
import 'examples/material2_ui/tabs.dart';
import 'examples/material2_ui/toolbar.dart';
import 'examples/material2_ui/tree.dart';
import 'examples/scroll/axes.dart';
import 'examples/scroll/basic.dart';
import 'examples/scroll/editor.dart';
import 'examples/scroll/list.dart';
import 'examples/scroll/mixed.dart';
import 'examples/scroll/nested.dart';
import 'examples/scroll/pages.dart';
import 'examples/scroll/performance.dart';
import 'examples/scroll/physics.dart';
import 'examples/scroll/position.dart';
import 'examples/scroll/recycle.dart';
import 'examples/scroll/refresh.dart';
import 'examples/scroll/single.dart';
import 'examples/scroll/table.dart';
import 'examples/scroll/tiles.dart';
import 'examples/win_ui/appearance.dart';
import 'examples/win_ui/appointment.dart';
import 'examples/win_ui/buttons.dart';
import 'examples/win_ui/color.dart';
import 'examples/win_ui/details.dart';
import 'examples/win_ui/dialogs.dart';
import 'examples/win_ui/documents.dart';
import 'examples/win_ui/fields.dart';
import 'examples/win_ui/files.dart';
import 'examples/win_ui/menus.dart';
import 'examples/win_ui/navigation.dart';
import 'examples/win_ui/options.dart';
import 'examples/win_ui/progress.dart';
import 'examples/win_ui/search.dart';
import 'examples/win_ui/start.dart';
import 'examples/win_ui/tiles.dart';
import 'examples/win_ui/window.dart';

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

/// 在同一个节点上比较当前帧和过渡目标。
@Preview(name: '读取当前帧与目标', group: 'Div', size: .new(640, 120))
Widget divElement() => const ElementExample();

/// 同一个目标值分别交给 Flutter 和独立渲染节点。外层只负责接入预览环境的输入路径。
@Preview(name: '独立解析和渲染', group: 'Div', size: .new(640, 156))
Widget divEngines() => const Div(
  event: .new(behavior: .deferToChild),
  child: EnginesExample(),
);

/// 点击开始测试，对照 Flutter 基础组件与 Div 的 100 行挂载耗时。
@Preview(name: '挂载性能：100 行', group: 'Div', size: .new(640, 256))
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

/// 上下滚，左右滚。
@Preview(name: '上下滚，左右滚', group: 'Scroll', size: .new(640, 288))
Widget scrollBasic() => const ScrollBasic();

/// 正文短时收缩，长时滚动。
@Preview(name: '短文与长文', group: 'Scroll', size: .new(640, 296))
Widget scrollSingle() => const ScrollSingle();

/// 同一组内容，比较安卓触边拉伸与 iOS 回弹。
@Preview(name: '拉伸与回弹', group: 'Scroll', size: .new(640, 284))
Widget scrollPhysics() => const ScrollPhysicsExample();

/// 定位到开头和末尾。
@Preview(name: '定位到开头和末尾', group: 'Scroll', size: .new(640, 286))
Widget scrollPosition() => const ScrollPositionExample();

/// 十万行，按行号跳转。
@Preview(name: '十万行，按行号跳转', group: 'Scroll', size: .new(640, 348))
Widget scrollList() => const ScrollList();

/// 标题和高低不同的段落。
@Preview(name: '标题和高低不同的段落', group: 'Scroll', size: .new(640, 304))
Widget scrollMixed() => const ScrollMixed();

/// 等高网格和瀑布流。
@Preview(name: '等高网格和瀑布流', group: 'Scroll', size: .new(640, 348))
Widget scrollTiles() => const ScrollTiles();

/// 复用分组标题和普通行。
@Preview(name: '复用分组标题和普通行', group: 'Scroll', size: .new(640, 294))
Widget scrollRecycle() => const ScrollRecycle();

/// 横看列，竖看行。
@Preview(name: '横看列，竖看行', group: 'Scroll', size: .new(640, 352))
Widget scrollAxes() => const ScrollAxes();

/// 长行与自动换行。
@Preview(name: '长行与自动换行', group: 'Scroll', size: .new(640, 354))
Widget scrollEditor() => const ScrollEditor();

/// 固定表头和第一列。
@Preview(name: '固定表头和第一列', group: 'Scroll', size: .new(640, 338))
Widget scrollTable() => const ScrollTable();

/// 下拉刷新。
@Preview(name: '下拉刷新', group: 'Scroll', size: .new(640, 308))
Widget scrollRefresh() => const ScrollRefresh();

/// 整页翻动。
@Preview(name: '整页翻动', group: 'Scroll', size: .new(640, 282))
Widget scrollPages() => const ScrollPages();

/// 先收起标题，再滚动列表。
@Preview(name: '先收起标题，再滚动列表', group: 'Scroll', size: .new(640, 306))
Widget scrollNested() => const ScrollNested();

/// Compare ListView and VirtualList with the same fixed-height rows.
@Preview(
  name: 'List benchmark: 100,000 rows',
  group: 'Scroll',
  size: .new(640, 480),
)
Widget scrollListPerformance() => const ScrollPerformance.list();

/// Compare GridView and VirtualGrid with the same two-column layout.
@Preview(
  name: 'Grid benchmark: 100,000 items',
  group: 'Scroll',
  size: .new(640, 480),
)
Widget scrollGridPerformance() => const ScrollPerformance.grid();

/// 第一个 Material 2 按钮。
@Preview(name: '第一个 Material 2 按钮', group: 'Material 2', size: .new(640, 184))
Widget m2Start() => const M2StartExample();

/// 选择份数与加入清单。
@Preview(name: '选择份数与加入清单', group: 'Material 2', size: .new(640, 274))
Widget m2Buttons() => const M2StartExample(child: M2ButtonsExample());

/// 卡片里的通知设置。
@Preview(name: '卡片里的通知设置', group: 'Material 2', size: .new(640, 324))
Widget m2Settings() => const M2StartExample(child: M2SettingsExample());

/// 报名表的校验与提交。
@Preview(name: '报名表的校验与提交', group: 'Material 2', size: .new(640, 406))
Widget m2Form() => const M2StartExample(child: M2FormExample());

/// 单选、多选与标签筛选。
@Preview(name: '单选、多选与标签筛选', group: 'Material 2', size: .new(640, 410))
Widget m2Choices() => const M2StartExample(child: M2ChoicesExample());

/// 搜索城市与多选交通方式。
@Preview(name: '搜索城市与多选交通方式', group: 'Material 2', size: .new(640, 398))
Widget m2Select() => const M2StartExample(child: M2SelectExample());

/// 省市联动。
@Preview(name: '省市联动', group: 'Material 2', size: .new(640, 376))
Widget m2Picker() => const M2StartExample(child: M2PickerExample());

/// 预约日期与时间。
@Preview(name: '预约日期与时间', group: 'Material 2', size: .new(640, 570))
Widget m2Schedule() => const M2StartExample(child: M2ScheduleExample());

/// 用滑块调整进度。
@Preview(name: '用滑块调整进度', group: 'Material 2', size: .new(640, 256))
Widget m2Progress() => const M2StartExample(child: M2ProgressExample());

/// 勾选文件与按大小排序。
@Preview(name: '勾选文件与按大小排序', group: 'Material 2', size: .new(640, 338))
Widget m2Table() => const M2StartExample(child: M2TableExample());

/// 展开项目目录。
@Preview(name: '展开项目目录', group: 'Material 2', size: .new(640, 322))
Widget m2Tree() => const M2StartExample(child: M2TreeExample());

/// 顶栏、底栏和页面切换。
@Preview(name: '顶栏、底栏和页面切换', group: 'Material 2', size: .new(640, 318))
Widget m2Navigation() => const M2StartExample(child: M2NavigationExample());

/// 两页正文高度不同，固定预览的顶部，避免切换时页签随内容重新居中。
@Preview(name: '草稿与预览', group: 'Material 2', size: .new(640, 306))
Widget m2Tabs() => const M2StartExample(
  child: Div(
    style: .new(alignment: .topCenter),
    child: M2TabsExample(),
  ),
);

/// 用菜单管理文件。
@Preview(name: '用菜单管理文件', group: 'Material 2', size: .new(640, 384))
Widget m2Menus() => const M2StartExample(child: M2MenusExample());

/// 浮动工具栏与自定义面板。
@Preview(name: '浮动工具栏与自定义面板', group: 'Material 2', size: .new(640, 298))
Widget m2Toolbar() => const M2StartExample(child: M2ToolbarExample());

/// 短提示与可撤销消息。
@Preview(name: '短提示与可撤销消息', group: 'Material 2', size: .new(640, 314))
Widget m2Feedback() => const M2StartExample(child: M2FeedbackExample());

/// 从抽屉选择并确认。
@Preview(name: '从抽屉选择并确认', group: 'Material 2', size: .new(640, 418))
Widget m2Overlays() => const M2StartExample(child: M2OverlaysExample());

/// 第一个 Windows 按钮。
@Preview(name: '第一个 Windows 按钮', group: 'Windows', size: .new(640, 184))
Widget winStart() => const WinStartExample();

/// 切换平面和 Aero 外观。
@Preview(name: '切换平面和 Aero 外观', group: 'Windows', size: .new(640, 258))
Widget winAppearance() => const WinStartExample(child: WinAppearanceExample());

/// 普通按钮、命令和连续操作。
@Preview(name: '普通按钮、命令和连续操作', group: 'Windows', size: .new(640, 294))
Widget winButtons() => const WinStartExample(child: WinButtonsExample());

/// 设置分组与互斥选项。
@Preview(name: '设置分组与互斥选项', group: 'Windows', size: .new(640, 338))
Widget winOptions() => const WinStartExample(child: WinOptionsExample());

/// 文件名、格式与质量。
@Preview(name: '文件名、格式与质量', group: 'Windows', size: .new(640, 332))
Widget winFields() => const WinStartExample(child: WinFieldsExample());

/// 搜索建议与命令行。
@Preview(name: '搜索建议与命令行', group: 'Windows', size: .new(640, 358))
Widget winSearch() => const WinStartExample(child: WinSearchExample());

/// 日历与时间字段。
@Preview(name: '日历与时间字段', group: 'Windows', size: .new(640, 554))
Widget winAppointment() =>
    const WinStartExample(child: WinAppointmentExample());

/// 色板与自定义颜色。
@Preview(name: '色板与自定义颜色', group: 'Windows', size: .new(640, 514))
Widget winColor() => const WinStartExample(child: WinColorExample());

/// 文件菜单与右键菜单。
@Preview(name: '文件菜单与右键菜单', group: 'Windows', size: .new(640, 366))
Widget winMenus() => const WinStartExample(child: WinMenusExample());

/// 重命名与查看属性。
@Preview(name: '重命名与查看属性', group: 'Windows', size: .new(640, 472))
Widget winDialogs() => const WinStartExample(child: WinDialogsExample());

/// 自适应侧栏与账户信息。
@Preview(name: '自适应侧栏与账户信息', group: 'Windows', size: .new(640, 332))
Widget winNavigation() => const WinStartExample(child: WinNavigationExample());

/// 多文档页签与文本编辑。
@Preview(name: '多文档页签与文本编辑', group: 'Windows', size: .new(640, 372))
Widget winDocuments() => const WinStartExample(child: WinDocumentsExample());

/// 分栏浏览文件。
@Preview(name: '分栏浏览文件', group: 'Windows', size: .new(640, 350))
Widget winFiles() => const WinStartExample(child: WinFilesExample());

/// 排序与调整列宽。
@Preview(name: '排序与调整列宽', group: 'Windows', size: .new(640, 264))
Widget winDetails() => const WinStartExample(child: WinDetailsExample());

/// 进度与历史曲线。
@Preview(name: '进度与历史曲线', group: 'Windows', size: .new(640, 354))
Widget winProgress() => const WinStartExample(child: WinProgressExample());

/// 在任务栏恢复便笺窗口。
@Preview(name: '在任务栏恢复便笺窗口', group: 'Windows', size: .new(640, 436))
Widget winWindow() => const WinStartExample(child: WinWindowExample());

/// 磁贴和快捷操作。
@Preview(name: '磁贴和快捷操作', group: 'Windows', size: .new(640, 378))
Widget winTiles() => const WinStartExample(child: WinTilesExample());
