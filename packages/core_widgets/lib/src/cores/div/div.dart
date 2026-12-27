import 'package:flutter/foundation.dart' show ValueListenable, internal, protected;
import 'package:flutter/widgets.dart' hide Semantics;

import 'element/element.dart' show DivElement;
import '../../events/event.dart' show Event;
import 'render/div.dart' show RenderDiv;
import 'semantics/semantics.dart' show Semantics;
import 'style/context.dart' show StyleContext;
import 'style/dependency_scope.dart' show StyleDependencyScope;
import 'style/state/build_dependency_phase.dart' show BuildDependencyPhase;
import '../style/theme_mode.dart' show ThemeModeProvider;
import '../../styles/style/style.dart' show Style, StyleVariants;

/// Div：盒模型 + 样式 + 事件节点。
///
/// [Style.width] 和 [Style.height] 指定的是盒子自身的尺寸，默认只限制子组件的最大尺寸，
/// 不会像 [SizedBox] 一样强制子组件撑满。没有自然尺寸的 [CustomPaint] 需要显式设置
/// [CustomPaint.size]，或在有界的内容区用 [SizedBox.expand] 包裹。
class Div extends RenderObjectWidget {
  /// 创建单子视图，基础光标由 [event] 配置。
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

  /// 将 [context] 视为只读样式上下文，调用本身不订阅、不创建包装对象。
  ///
  /// 仅调试模式检查祖先是否存在 [Div]。读取状态或变量时才订阅对应变化。
  static StyleContext of(BuildContext context) {
    assert(StyleDependencyScope.maybeHostOf(context) != null, 'No Div found in context.');
    return StyleContext(context);
  }

  /// [of] 的可空版本：context 之上没有 [Div] 时返回 null。
  static StyleContext? maybeOf(BuildContext context) =>
      StyleDependencyScope.maybeHostOf(context) == null ? null : StyleContext(context);

  @override
  RenderObjectElement createElement() => DivElement(this);

  // 只为使用物理单位的盒子订阅缩放变化，跨屏时即使样式是 const 也能重绘。
  void _syncPhysicalPixels(BuildContext context, RenderDiv render, Style? style) {
    if (style?.options?.physicalPixels == true) {
      render.syncDecorationPixelRatio(MediaQuery.maybeDevicePixelRatioOf(context));
    }
  }

  @override
  RenderDiv createRenderObject(BuildContext context) {
    final element = context as DivElement;
    final style = element.widgetStyle;
    final environment = StyleVariants.readEnvironmentStates(element, style);
    final render = RenderDiv(style: style, event: event, semantics: semantics, disabled: disabled, selected: selected);
    _syncPhysicalPixels(context, render, style);
    // 首次级联留到 attach，此处只记录样式变体实际订阅的明暗与断点位。
    if (environment != 0) render.syncEnvironmentStates(environment);
    render.bindElementHost(element);
    render.setStyleParent(StyleDependencyScope.maybeHostOf(context));
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, RenderDiv renderObject) {
    final element = context as DivElement;
    BuildDependencyPhase.withOrigin(element, () {
      final style = element.widgetStyle;
      final environment = StyleVariants.readEnvironmentStates(element, style);
      _syncPhysicalPixels(context, renderObject, style);
      renderObject.updateWidgetConfiguration(
        styleParent: StyleDependencyScope.maybeHostOf(element),
        style: style,
        event: event,
        semantics: semantics,
        disabled: disabled,
        selected: selected,
        environmentStates: environment,
        themeSwitch: ThemeModeProvider.switchingOf(element),
      );
    });
  }
}

/// 仅供内核在内容解包后调用子类的受保护方法，不随 [Div] 对外导出。
@internal
extension DivContentAccess on Div {
  Object? resolveChild(Object? value) => resolveContent(value);
}
