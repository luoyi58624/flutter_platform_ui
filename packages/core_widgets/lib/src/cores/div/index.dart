/// Div 的视图、交互与渲染接口。
///
/// 读普通节点从 [DivElement 的首挂和更新](element/README.md) 开始。
/// 单独使用：[样式求值](style/engin/README.md) · [输入](event/README.md) · [快照渲染](render/README.md)。
library;

// 视图、样式引擎与环境
export 'div.dart' show Div, DivContextExt, StyleContext;
export 'element/element.dart' show DivElement;
export 'transition.dart' show Transition;
export 'style/index.dart'
    show StyleEngin, ThemeModeProvider, ThemeModeData, BreakpointProvider, BreakpointContextExt, BreakpointData;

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

// 渲染对象与边框绘制
export 'render/render.dart' show RenderDiv;
export 'render/box_painter.dart' show DivBorderPainter;
