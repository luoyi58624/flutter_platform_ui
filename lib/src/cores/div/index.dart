library;

import 'package:flutter/foundation.dart' show ValueListenable;
import '../../official_widgets.dart';

import 'style/internal/responsive.dart' show EnvironmentStates;
import 'element/element.dart';

import 'event/event.dart';

import 'render/view.dart';
import 'style/dependency_scope.dart' show StyleDependencyScope;
import 'semantics.dart';
import 'style/state/build_dependency_phase.dart';

import 'style/style.dart';

import 'style_context.dart';
import 'theme_mode.dart' show ElThemeMode;

export 'breakpoint.dart'
    show ElBreakpoint, ElBreakpointContextExt, ElBreakpointData;
export 'element/element.dart' show ElViewElement;
export 'event/event.dart'
    show
        ElEvent,
        ElEventConfig,
        ElKeyboardActivation,
        ElEventDetails,
        ElPositionedEventDetails,
        ElGestureDetails,
        ElMotionEventDetails,
        ElPointerEventDetails,
        ElPanZoomEventDetails,
        ElTapEventDetails,
        ElLongPressEventDetails,
        ElDragEventDetails,
        ElScaleEventDetails,
        ElKeyEventDetails,
        ElFocusEventDetails,
        ElEventHandler,
        ElCancelEventHandler;
export 'foucs/util.dart' show ElFocusReason, ElFocusUtil;
export 'keep_focus.dart' show ElKeepFocus;
export 'render/layout_reference.dart' show LayoutReferenceBox;
export 'render/observer.dart' show ElViewRenderObserver;
export 'render/view.dart' show ElRenderView;
export 'semantics.dart' show ElSemantics, ElSemanticsExt;
export 'stop_propagation.dart' show ElStopPropagation;
export 'style/style.dart'
    show
        ElAnimation,
        ElAnimationDirection,
        ElAnimationFillMode,
        ElBorder,
        ElBorderAlign,
        ElBorderSide,
        ElBorderStyle,
        ElBoxShadow,
        ElClipper,
        ElFilter,
        ElLinearGradient,
        ElOutline,
        ElPointerEvents,
        ElStyle,
        ElStyleOptions,
        ElTextOptions,
        ElTransform,
        ElTransition,
        ElTransitionField,
        ElUserSelect;
export 'style/dependency_scope.dart' show StyleDependencyScope;
export 'style/dimension.dart' show ElDimension, ElLengthKind;
export 'style/resolved/inherited_vars.dart' show ElInheritedVars;
export 'style/resolved/style.dart'
    show ElInheritedBox, ElInheritedText, ElResolvedBox, ElResolvedStyle;
export 'style/state/vars_dependents.dart' show VarsBuildDependents;
export 'style_context.dart' show ElStyleContext;
export 'text/engine.dart' show ElTextResolver;
export 'text/painter.dart' show ElTextPainter;
export 'theme_mode.dart' show ElThemeMode, ElThemeModeData;

/// ElView：盒模型 + 样式 + 事件节点。
class ElView extends RenderObjectWidget {
  /// 创建单子视图，基础光标由 [event] 配置。
  const ElView({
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
  /// 元素，例如 [Positioned]、[Expanded]、[Flexible]、[Spacer]。这些组件只
  /// 能由对应的 Flutter `Stack` / `Flex` 消费。开发模式会对此类错误抛出断言。
  final Object? child;

  /// 基础样式与状态变体，非常用文本配置通过 [ElStyle.textOptions] 声明。
  final ElStyle? style;

  /// 事件配置（pointer / tap / longPress / drag / scale / keyboard / focus）。
  ///
  /// 显式事件配置、按压反馈和焦点相关变体按需启用事件派发器。
  final ElEvent? event;

  /// 语义配置。用于向读屏等辅助技术暴露 label / role / state / action。
  final ElSemantics? semantics;

  /// 焦点节点，由调用方持有。传 null 时，自动聚焦、焦点样式或键盘回调
  /// 按需创建并持有内部节点。
  final FocusNode? focusNode;

  /// 向最近的 [FocusScope] 登记自动聚焦，作用域已有焦点时不抢焦点。
  ///
  /// 每次挂载到作用域只登记一次；禁用期间不登记，恢复启用后再参与。
  /// 自动聚焦不会添加按钮语义。键盘点击需通过 [ElEventConfig.keyboardActivation] 声明。
  final bool autofocus;

  /// 是否禁用，驱动 [ElStyle.onDisabled]，并阻止指针交互与焦点获取。
  ///
  /// 进入禁用时取消自身及后代进行中的交互；不改变 [selected]。
  final bool disabled;

  /// 是否选中，由调用方控制并驱动 [ElStyle.onSelected] 样式。
  final bool selected;

  /// 最近 ElView 的只读样式上下文，读取状态或变量时自动订阅对应变化。
  static ElStyleContext of(BuildContext context) {
    assert(StyleContextAccess.isAvailable(context), 'No ElView found in context.');
    return StyleContextAccess.read(context);
  }

  /// [of] 的可空版本：context 之上无ElView 时返回 null。
  static ElStyleContext? maybeOf(BuildContext context) {
    if (!StyleContextAccess.isAvailable(context)) return null;
    return StyleContextAccess.read(context);
  }

  @override
  RenderObjectElement createElement() => ElViewElement(this);

  // 只为使用物理单位的盒子订阅缩放变化，跨屏时即使样式是 const 也能重绘。
  void _syncPhysicalPixels(BuildContext context, ElRenderView render) {
    if (style?.options?.physicalPixels == true) {
      render.syncDecorationPixelRatio(MediaQuery.maybeDevicePixelRatioOf(context));
    }
  }

  @override
  ElRenderView createRenderObject(BuildContext context) {
    final element = context as ElViewElement;
    final render = ElRenderView(
      style: style,
      event: event,
      semantics: semantics,
      disabled: disabled,
      selected: selected,
    );
    _syncPhysicalPixels(context, render);
    // 首次级联留到 attach，此处只记录样式变体实际订阅的明暗与断点位。
    render.syncEnvironmentStates(EnvironmentStates.read(element, style));
    render.bindElementHost(element);
    render.setStyleParent(StyleDependencyScope.maybeHostOf(context));
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, ElRenderView renderObject) {
    final element = context as ElViewElement;
    BuildDependencyPhase.withOrigin(element, () {
      _syncPhysicalPixels(context, renderObject);
      renderObject.updateWidgetConfiguration(
        styleParent: StyleDependencyScope.maybeHostOf(element),
        style: style,
        event: event,
        semantics: semantics,
        disabled: disabled,
        selected: selected,
        environmentStates: EnvironmentStates.read(element, style),
        themeSwitch: ElThemeMode.switchingOf(element),
      );
    });
  }
}
