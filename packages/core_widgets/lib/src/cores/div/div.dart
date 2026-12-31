import 'package:flutter/foundation.dart' show ValueListenable, internal, protected;
import 'package:flutter/painting.dart' as flutter show TextStyle;

import '../../../flutter_widgets.dart';

import '../../events/event.dart' show Event;
import '../../extensions/brightness.dart' show BrightnessExt;
import '../../styles/style/style.dart' show DivState, Style;
import 'element/element.dart' show DivElement, DivElementBinding, DivInheritance, DivInput;
import 'render/render.dart' show RenderDiv;
import 'semantics/semantics.dart' show Semantics;
import 'style/theme_mode.dart' show ThemeModeProvider;
import 'text/engine.dart' show TextContent;
import 'text/inline.dart' show SelfScaledWidgetSpan;

part 'style/context.dart';

/// Div：盒模型 + 样式 + 事件节点。
///
/// [Style.width] 和 [Style.height] 指定的是盒子自身的尺寸，默认只限制子组件的最大尺寸，
/// 不会像 [SizedBox] 一样强制子组件撑满。没有自然尺寸的 [CustomPaint] 需要显式设置
/// [CustomPaint.size]，或在有界的内容区用 [SizedBox.expand] 包裹。
class Div extends RenderObjectWidget {
  /// 创建单子视图，鼠标光标由 [Style.cursor] 配置。
  const Div({
    super.key,
    this.style,
    this.event,
    this.semantics,
    this.focusNode,
    this.autofocus = false,
    this.disabled = false,
    this.selected = false,
    this.child,
  });

  /// 子内容。Widget 原样渲染；Iterable 默认走 rich inline；其他值渲染为文本。
  ///
  /// 传入 [ValueListenable] 时订阅其当前值；普通文本通知直接更新渲染层，
  /// 不重建本节点。Widget、富文本等结构型内容仍由 Element 协调子树；
  /// 独立图标与文字之间切换会重新同步缩放。只监听顶层来源，销毁由调用方负责。
  ///
  /// 不能把 Flutter [ParentDataWidget] 直接作为本节点的 child 或 Iterable
  /// 元素。`Positioned` 应直接放在配套的 `Stack` 中，[Expanded]、[Flexible]、
  /// [Spacer] 则应放在 [Flex] 中。开发模式会对此类错误抛出断言。
  final Object? child;

  /// 子类可在顶层 [ValueListenable] 解包后，为内容添加语义或焦点边界。
  ///
  /// 默认保留原内容。此方法只参与子树构建，不处理普通文本的原地更新。
  @protected
  Object? resolveContent(Object? child) => child;

  /// 基础样式与状态变体，非常用文本配置通过 [Style.textOptions] 声明。
  final Style? style;

  /// 事件配置（pointer / tap / longPress / drag / scale / keyboard / focus）。
  ///
  /// 显式事件配置、按压反馈和焦点相关变体按需启用事件派发器。
  final Event? event;

  /// 语义配置。用于向读屏等辅助技术暴露 label / role / state / action。
  final Semantics? semantics;

  /// 焦点节点，由调用方持有。自动聚焦、焦点样式或启用键盘激活的点击控件
  /// 按需创建内部节点。仅监听冒泡的按键不会添加遍历落点。
  final FocusNode? focusNode;

  /// 向最近的 [FocusScope] 登记自动聚焦，作用域已有焦点时不抢焦点。
  ///
  /// 每次挂载到作用域只登记一次；禁用期间不登记，恢复启用后再参与。
  /// 自动聚焦不会添加按钮语义。键盘点击需通过 [EventConfig.keyboardActivation] 声明。
  final bool autofocus;

  /// 是否禁用，驱动 [Style.onDisabled]，并阻止指针交互与焦点获取。
  ///
  /// 进入禁用时取消自身及后代进行中的交互；不改变 [selected]。
  final bool disabled;

  /// 是否选中，由调用方控制并驱动 [Style.onSelected] 样式。
  final bool selected;

  /// 定位 [context] 上方最近的 [Div]，读取具体状态或变量时才登记订阅。
  ///
  /// 指定 [brightness] 后，返回值上的变量和主题 getter 默认读取对应的亮表或暗表。
  /// 不传时跟随当前主题，不改变页面或其他读者的明暗。
  /// 同一次构建中可复用返回值，避免反复查找祖先。没有祖先时请用 [maybeOf]。
  static StyleContext of(BuildContext context, {Brightness? brightness}) {
    final view = StyleContext._(context as Element, DivInheritance.nearest(context), brightness);
    assert(view._host != null, 'No Div found in context.');
    return view;
  }

  /// [of] 的可空版本：context 之上没有 [Div] 时返回 null。
  static StyleContext? maybeOf(BuildContext context) {
    final host = DivInheritance.nearest(context);
    return host == null ? null : ._(context as Element, host);
  }

  /// 创建负责求值、输入和订阅的节点；应用从已挂载的子树用 `Div.of(context).element` 访问。
  @override
  DivElement createElement() => DivElement(this);

  /// 在节点中解析首帧，直接构造一个渲染盒，不在 attach 后补交声明。
  @override
  RenderDiv createRenderObject(BuildContext context) => (context as DivElement).createBox();

  /// 在同一节点合并新的声明、环境和受控状态，再按需提交当前帧。
  @override
  void updateRenderObject(BuildContext context, RenderDiv renderObject) => (context as DivElement).syncWidget();
}

/// 仅供内核在内容解包后调用子类的受保护方法，不随 [Div] 对外导出。
@internal
extension DivContentAccess on Div {
  Object? resolveChild(Object? value) => resolveContent(value);

  /// 只有组件层能创建行内子树。普通文字和图标直接使用文本引擎的片段。
  static List<InlineSpan> inlineChildren(Iterable items) => TextContent.inlineChildren(items, widgetSpan: _widgetSpan);

  /// 方向字形需要独立画布做 RTL 镜像；内联 Div 按真实基线对齐，避免重复计算 descent。
  static WidgetSpan _widgetSpan(Object child) {
    if (child is IconData) {
      return SelfScaledWidgetSpan.baseline(Div(style: _directionalGlyphStyle, child: child));
    }
    return WidgetSpan(
      alignment: child is Div ? .baseline : .bottom,
      baseline: child is Div ? .alphabetic : null,
      child: child as Widget,
    );
  }

  static const _directionalGlyphStyle = Style(
    alignment: .center,
    fontWeight: .normal,
    fontVariationSettings: [],
    textOptions: .new(textScaler: TextScaler.noScaling),
  );
}
