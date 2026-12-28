/// Div 的视图、交互与渲染接口。
library;

// 视图、样式引擎与环境
export 'div.dart' show Div;
export 'style/index.dart'
    show
        StyleEngin,
        StyleContext,
        InheritedVars,
        ThemeModeProvider,
        ThemeModeData,
        BreakpointProvider,
        BreakpointContextExt,
        BreakpointData;

// 事件（声明从 event.dart 导入）
export 'stop_propagation.dart' show StopPropagation;
export 'event/index.dart'
    show
        EventEngin,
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
        FocusEventDetails;

// 焦点与语义
export 'focus/keep_focus.dart' show KeepFocusScope;
export 'semantics/semantics.dart' show Semantics, SemanticsExt;

// 文本解析与绘制
export 'text/engine.dart' show TextResolver;
export 'text/painter.dart' show TextPainter;

// 渲染对象和观察接口
export 'render/div.dart' show RenderDiv;
export 'render/observer.dart' show DivRenderObserver, DivStyleBinding;
export 'render/box_painter.dart' show DivBorderPainter;
