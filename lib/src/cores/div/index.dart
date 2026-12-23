/// 视图模块的公开 API。仅在这里用 show 列出对外名称，内部实现直接导入所属库。
library;

// 视图与样式上下文
export 'view.dart' show ElView;
export 'style/context.dart' show ElStyleContext;
export 'style/environment/breakpoint.dart' show ElBreakpoint, ElBreakpointContextExt, ElBreakpointData;
export 'style/environment/theme_mode.dart' show ElThemeMode, ElThemeModeData;

// 样式声明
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
export 'style/dimension.dart' show ElDimension, ElLengthKind;

// 事件、焦点与语义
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
        ElFocusReason,
        ElEventHandler,
        ElCancelEventHandler;
export 'event/stop_propagation.dart' show ElStopPropagation;
export 'focus/keep_focus.dart' show ElKeepFocus;
export 'semantics/semantics.dart' show ElSemantics, ElSemanticsExt;

// 文本解析与绘制
export 'text/engine.dart' show ElTextResolver;
export 'text/painter.dart' show ElTextPainter;

// 渲染对象、观察接口与已解析的样式
export 'render/view.dart' show ElRenderView;
export 'render/observer.dart' show ElViewRenderObserver;
export 'style/resolved/style.dart' show ElResolvedBox, ElResolvedStyle, ElInheritedBox, ElInheritedText;
export 'style/resolved/inherited_vars.dart' show ElInheritedVars;
