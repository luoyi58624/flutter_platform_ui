/// Div 的视图、交互与渲染接口。
library;

// 视图与环境
export 'div.dart' show Div;
export 'style/context.dart' show StyleContext;
export 'style/resolved/inherited_vars.dart' show InheritedVars;
export 'style/environment/breakpoint.dart' show BreakpointProvider, BreakpointContextExt, BreakpointData;
export 'style/environment/theme_mode.dart' show ThemeModeProvider, ThemeModeData;

// 事件、焦点与语义
export 'event/event.dart'
    show
        Event,
        EventConfig,
        KeyboardActivation,
        EventDetails,
        PositionedEventDetails,
        GestureDetails,
        MotionEventDetails,
        PointerEventDetails,
        PanZoomEventDetails,
        TapEventDetails,
        LongPressEventDetails,
        DragEventDetails,
        ScaleEventDetails,
        KeyEventDetails,
        FocusEventDetails,
        EventHandler,
        CancelEventHandler;
export 'event/stop_propagation.dart' show StopPropagation;
export 'focus/keep_focus.dart' show KeepFocusScope;
export 'semantics/semantics.dart' show Semantics, SemanticsExt;

// 文本解析与绘制
export 'text/engine.dart' show TextResolver;
export 'text/painter.dart' show TextPainter;

// 渲染对象和观察接口
export 'render/div.dart' show RenderDiv;
export 'render/observer.dart' show DivRenderObserver, DivStyleBinding;
export 'render/box_painter.dart' show DivBorderPainter;
