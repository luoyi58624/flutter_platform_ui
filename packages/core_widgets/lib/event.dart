/// 事件入口。导出交互声明、事件详情、回调类型和传播控制，不公开内部分发实现。
library;

export 'src/events/event.dart'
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
export 'src/events/stop_propagation.dart' show StopPropagation;
