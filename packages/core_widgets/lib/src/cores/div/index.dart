/// 视图模块的公开 API。仅在这里用 show 列出对外名称，内部实现直接导入所属库。
library;

// 视图与样式上下文
export 'div.dart' show Div;
export 'style/context.dart' show StyleContext;
export 'style/environment/breakpoint.dart' show BreakpointProvider, BreakpointContextExt, BreakpointData;
export 'style/environment/theme_mode.dart' show ThemeModeProvider, ThemeModeData;

// 样式声明
export '../../styles/style/box_shadow.dart' show BoxShadow;
export '../../styles/style/style.dart'
    show
        Animation,
        AnimationDirection,
        AnimationFillMode,
        Border,
        BorderAlign,
        BorderSide,
        BorderStyle,
        Clipper,
        Filter,
        LinearGradient,
        Outline,
        PointerEvents,
        Style,
        StyleOptions,
        TextOptions,
        Transform,
        Transition,
        TransitionField,
        UserSelect;
export '../../styles/style/dimension.dart' show Dimension, LengthKind;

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
        FocusReason,
        EventHandler,
        CancelEventHandler;
export 'event/stop_propagation.dart' show StopPropagation;
export 'focus/keep_focus.dart' show KeepFocusScope;
export 'semantics/semantics.dart' show Semantics, SemanticsExt;

// 文本解析与绘制
export 'text/engine.dart' show TextResolver;
export 'text/painter.dart' show TextPainter;

// 渲染对象、观察接口与已解析的样式
export 'render/div.dart' show RenderDiv;
export 'render/observer.dart' show DivRenderObserver, DivStyleBinding;
export '../../styles/style/resolved.dart' show ResolvedBox, ResolvedStyle, InheritedBox, InheritedText;
export 'style/resolved/inherited_vars.dart' show InheritedVars;
export 'render/box_painter.dart' show DivBorderPainter;
