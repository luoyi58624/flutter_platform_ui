// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$EventConfig implements ElMergeModel<EventConfig> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! EventConfig || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as EventConfig;
    return $self.doubleTapInterval == other.doubleTapInterval &&
        $self.ignoreDoubleTapDelay == other.ignoreDoubleTapDelay &&
        $self.longPressDelay == other.longPressDelay &&
        $ElGenUtil.valueEquals($self.longPressDevices, other.longPressDevices) &&
        $self.longPressCancelDistance == other.longPressCancelDistance &&
        $self.tapCancelDistance == other.tapCancelDistance &&
        $self.delayTouchDown == other.delayTouchDown &&
        $self.delayTouchUp == other.delayTouchUp &&
        $self.keyboardActivation == other.keyboardActivation &&
        $self.keyRepeatInterval == other.keyRepeatInterval &&
        $self.dragStartDistance == other.dragStartDistance &&
        $ElGenUtil.valueEquals($self.dragDevices, other.dragDevices);
  }

  @override
  int get hashCode {
    final $self = this as EventConfig;
    return Object.hash(
      runtimeType,
      $self.doubleTapInterval.hashCode,
      $self.ignoreDoubleTapDelay.hashCode,
      $self.longPressDelay.hashCode,
      $ElGenUtil.valueHash($self.longPressDevices),
      $self.longPressCancelDistance.hashCode,
      $self.tapCancelDistance.hashCode,
      $self.delayTouchDown.hashCode,
      $self.delayTouchUp.hashCode,
      $self.keyboardActivation.hashCode,
      $self.keyRepeatInterval.hashCode,
      $self.dragStartDistance.hashCode,
      $ElGenUtil.valueHash($self.dragDevices),
    );
  }

  EventConfig copyWith({
    Object? doubleTapInterval = $absent,
    Object? ignoreDoubleTapDelay = $absent,
    Object? longPressDelay = $absent,
    Object? longPressDevices = $absent,
    Object? longPressCancelDistance = $absent,
    Object? tapCancelDistance = $absent,
    Object? delayTouchDown = $absent,
    Object? delayTouchUp = $absent,
    Object? keyboardActivation = $absent,
    Object? keyRepeatInterval = $absent,
    Object? dragStartDistance = $absent,
    Object? dragDevices = $absent,
  }) {
    final $self = this as EventConfig;
    return EventConfig(
      doubleTapInterval: identical(doubleTapInterval, $absent)
          ? $self.doubleTapInterval
          : doubleTapInterval as Duration?,
      ignoreDoubleTapDelay: identical(ignoreDoubleTapDelay, $absent)
          ? $self.ignoreDoubleTapDelay
          : ignoreDoubleTapDelay as bool?,
      longPressDelay: identical(longPressDelay, $absent) ? $self.longPressDelay : longPressDelay as Duration?,
      longPressDevices: identical(longPressDevices, $absent)
          ? $self.longPressDevices
          : longPressDevices as Set<PointerDeviceKind>?,
      longPressCancelDistance: identical(longPressCancelDistance, $absent)
          ? $self.longPressCancelDistance
          : (longPressCancelDistance as num?)?.toDouble(),
      tapCancelDistance: identical(tapCancelDistance, $absent)
          ? $self.tapCancelDistance
          : (tapCancelDistance as num?)?.toDouble(),
      delayTouchDown: identical(delayTouchDown, $absent) ? $self.delayTouchDown : delayTouchDown as Duration?,
      delayTouchUp: identical(delayTouchUp, $absent) ? $self.delayTouchUp : delayTouchUp as Duration?,
      keyboardActivation: identical(keyboardActivation, $absent)
          ? $self.keyboardActivation
          : keyboardActivation as KeyboardActivation?,
      keyRepeatInterval: identical(keyRepeatInterval, $absent)
          ? $self.keyRepeatInterval
          : keyRepeatInterval as Duration?,
      dragStartDistance: identical(dragStartDistance, $absent)
          ? $self.dragStartDistance
          : (dragStartDistance as num?)?.toDouble(),
      dragDevices: identical(dragDevices, $absent) ? $self.dragDevices : dragDevices as Set<PointerDeviceKind>?,
    );
  }

  @override
  EventConfig merge(EventConfig? other) {
    final $self = this as EventConfig;
    if (other == null) return $self;

    return EventConfig(
      doubleTapInterval: other.doubleTapInterval ?? $self.doubleTapInterval,
      ignoreDoubleTapDelay: other.ignoreDoubleTapDelay ?? $self.ignoreDoubleTapDelay,
      longPressDelay: other.longPressDelay ?? $self.longPressDelay,
      longPressDevices: other.longPressDevices ?? $self.longPressDevices,
      longPressCancelDistance: other.longPressCancelDistance ?? $self.longPressCancelDistance,
      tapCancelDistance: other.tapCancelDistance ?? $self.tapCancelDistance,
      delayTouchDown: other.delayTouchDown ?? $self.delayTouchDown,
      delayTouchUp: other.delayTouchUp ?? $self.delayTouchUp,
      keyboardActivation: other.keyboardActivation ?? $self.keyboardActivation,
      keyRepeatInterval: other.keyRepeatInterval ?? $self.keyRepeatInterval,
      dragStartDistance: other.dragStartDistance ?? $self.dragStartDistance,
      dragDevices: other.dragDevices ?? $self.dragDevices,
    );
  }
}

mixin _$Event implements ElMergeModel<Event> {
  Event copyWith({
    Object? config = $absent,
    Object? behavior = $absent,
    Object? cursor = $absent,
    Object? onPointerEnter = $absent,
    Object? onPointerHover = $absent,
    Object? onPointerExit = $absent,
    Object? onPointerDown = $absent,
    Object? onPointerMove = $absent,
    Object? onPointerUp = $absent,
    Object? onPointerCancel = $absent,
    Object? onPointerPanZoomStart = $absent,
    Object? onPointerPanZoomUpdate = $absent,
    Object? onPointerPanZoomEnd = $absent,
    Object? onPointerSignal = $absent,
    Object? onTapDown = $absent,
    Object? onTapUp = $absent,
    Object? onTap = $absent,
    Object? onDoubleTap = $absent,
    Object? onDoubleTapDown = $absent,
    Object? onTripleTap = $absent,
    Object? onTripleTapDown = $absent,
    Object? onSecondaryTapDown = $absent,
    Object? onSecondaryTapUp = $absent,
    Object? onSecondaryTap = $absent,
    Object? onTertiaryTapDown = $absent,
    Object? onTertiaryTapUp = $absent,
    Object? onTertiaryTap = $absent,
    Object? onForwardTapDown = $absent,
    Object? onForwardTapUp = $absent,
    Object? onForwardTap = $absent,
    Object? onBackTapDown = $absent,
    Object? onBackTapUp = $absent,
    Object? onBackTap = $absent,
    Object? onLongPress = $absent,
    Object? onTapCancel = $absent,
    Object? onDragDown = $absent,
    Object? onDragStart = $absent,
    Object? onDragUpdate = $absent,
    Object? onDragEnd = $absent,
    Object? onDragCancel = $absent,
    Object? onVerticalDragStart = $absent,
    Object? onVerticalDragUpdate = $absent,
    Object? onVerticalDragEnd = $absent,
    Object? onVerticalDragCancel = $absent,
    Object? onHorizontalDragStart = $absent,
    Object? onHorizontalDragUpdate = $absent,
    Object? onHorizontalDragEnd = $absent,
    Object? onHorizontalDragCancel = $absent,
    Object? onScaleStart = $absent,
    Object? onScaleUpdate = $absent,
    Object? onScaleEnd = $absent,
    Object? onScaleCancel = $absent,
    Object? onRotationUpdate = $absent,
    Object? onKeyDown = $absent,
    Object? onKeyRepeat = $absent,
    Object? onKeyUp = $absent,
    Object? onFocus = $absent,
    Object? onBlur = $absent,
  }) {
    final $self = this as Event;
    return Event(
      config: identical(config, $absent) ? $self.config : config as EventConfig?,
      behavior: identical(behavior, $absent) ? $self.behavior : behavior! as HitTestBehavior,
      cursor: identical(cursor, $absent) ? $self.cursor : cursor as MouseCursor?,
      onPointerEnter: identical(onPointerEnter, $absent)
          ? $self.onPointerEnter
          : onPointerEnter as void Function(PointerEventDetails)?,
      onPointerHover: identical(onPointerHover, $absent)
          ? $self.onPointerHover
          : onPointerHover as void Function(PointerEventDetails)?,
      onPointerExit: identical(onPointerExit, $absent)
          ? $self.onPointerExit
          : onPointerExit as void Function(PointerEventDetails)?,
      onPointerDown: identical(onPointerDown, $absent)
          ? $self.onPointerDown
          : onPointerDown as void Function(PointerEventDetails)?,
      onPointerMove: identical(onPointerMove, $absent)
          ? $self.onPointerMove
          : onPointerMove as void Function(PointerEventDetails)?,
      onPointerUp: identical(onPointerUp, $absent)
          ? $self.onPointerUp
          : onPointerUp as void Function(PointerEventDetails)?,
      onPointerCancel: identical(onPointerCancel, $absent)
          ? $self.onPointerCancel
          : onPointerCancel as void Function(PointerCancelEvent)?,
      onPointerPanZoomStart: identical(onPointerPanZoomStart, $absent)
          ? $self.onPointerPanZoomStart
          : onPointerPanZoomStart as void Function(PointerEventDetails)?,
      onPointerPanZoomUpdate: identical(onPointerPanZoomUpdate, $absent)
          ? $self.onPointerPanZoomUpdate
          : onPointerPanZoomUpdate as void Function(PanZoomEventDetails)?,
      onPointerPanZoomEnd: identical(onPointerPanZoomEnd, $absent)
          ? $self.onPointerPanZoomEnd
          : onPointerPanZoomEnd as void Function(PointerEventDetails)?,
      onPointerSignal: identical(onPointerSignal, $absent)
          ? $self.onPointerSignal
          : onPointerSignal as void Function(PointerEventDetails)?,
      onTapDown: identical(onTapDown, $absent) ? $self.onTapDown : onTapDown as void Function(TapEventDetails)?,
      onTapUp: identical(onTapUp, $absent) ? $self.onTapUp : onTapUp as void Function(TapEventDetails)?,
      onTap: identical(onTap, $absent) ? $self.onTap : onTap as void Function(TapEventDetails)?,
      onDoubleTap: identical(onDoubleTap, $absent) ? $self.onDoubleTap : onDoubleTap as void Function(TapEventDetails)?,
      onDoubleTapDown: identical(onDoubleTapDown, $absent)
          ? $self.onDoubleTapDown
          : onDoubleTapDown as void Function(TapEventDetails)?,
      onTripleTap: identical(onTripleTap, $absent) ? $self.onTripleTap : onTripleTap as void Function(TapEventDetails)?,
      onTripleTapDown: identical(onTripleTapDown, $absent)
          ? $self.onTripleTapDown
          : onTripleTapDown as void Function(TapEventDetails)?,
      onSecondaryTapDown: identical(onSecondaryTapDown, $absent)
          ? $self.onSecondaryTapDown
          : onSecondaryTapDown as void Function(TapEventDetails)?,
      onSecondaryTapUp: identical(onSecondaryTapUp, $absent)
          ? $self.onSecondaryTapUp
          : onSecondaryTapUp as void Function(TapEventDetails)?,
      onSecondaryTap: identical(onSecondaryTap, $absent)
          ? $self.onSecondaryTap
          : onSecondaryTap as void Function(TapEventDetails)?,
      onTertiaryTapDown: identical(onTertiaryTapDown, $absent)
          ? $self.onTertiaryTapDown
          : onTertiaryTapDown as void Function(TapEventDetails)?,
      onTertiaryTapUp: identical(onTertiaryTapUp, $absent)
          ? $self.onTertiaryTapUp
          : onTertiaryTapUp as void Function(TapEventDetails)?,
      onTertiaryTap: identical(onTertiaryTap, $absent)
          ? $self.onTertiaryTap
          : onTertiaryTap as void Function(TapEventDetails)?,
      onForwardTapDown: identical(onForwardTapDown, $absent)
          ? $self.onForwardTapDown
          : onForwardTapDown as void Function(TapEventDetails)?,
      onForwardTapUp: identical(onForwardTapUp, $absent)
          ? $self.onForwardTapUp
          : onForwardTapUp as void Function(TapEventDetails)?,
      onForwardTap: identical(onForwardTap, $absent)
          ? $self.onForwardTap
          : onForwardTap as void Function(TapEventDetails)?,
      onBackTapDown: identical(onBackTapDown, $absent)
          ? $self.onBackTapDown
          : onBackTapDown as void Function(TapEventDetails)?,
      onBackTapUp: identical(onBackTapUp, $absent) ? $self.onBackTapUp : onBackTapUp as void Function(TapEventDetails)?,
      onBackTap: identical(onBackTap, $absent) ? $self.onBackTap : onBackTap as void Function(TapEventDetails)?,
      onLongPress: identical(onLongPress, $absent)
          ? $self.onLongPress
          : onLongPress as void Function(LongPressEventDetails)?,
      onTapCancel: identical(onTapCancel, $absent) ? $self.onTapCancel : onTapCancel as void Function(PointerEvent?)?,
      onDragDown: identical(onDragDown, $absent) ? $self.onDragDown : onDragDown as void Function(DragEventDetails)?,
      onDragStart: identical(onDragStart, $absent)
          ? $self.onDragStart
          : onDragStart as void Function(DragEventDetails)?,
      onDragUpdate: identical(onDragUpdate, $absent)
          ? $self.onDragUpdate
          : onDragUpdate as void Function(DragEventDetails)?,
      onDragEnd: identical(onDragEnd, $absent) ? $self.onDragEnd : onDragEnd as void Function(DragEventDetails)?,
      onDragCancel: identical(onDragCancel, $absent)
          ? $self.onDragCancel
          : onDragCancel as void Function(PointerEvent)?,
      onVerticalDragStart: identical(onVerticalDragStart, $absent)
          ? $self.onVerticalDragStart
          : onVerticalDragStart as void Function(DragEventDetails)?,
      onVerticalDragUpdate: identical(onVerticalDragUpdate, $absent)
          ? $self.onVerticalDragUpdate
          : onVerticalDragUpdate as void Function(DragEventDetails)?,
      onVerticalDragEnd: identical(onVerticalDragEnd, $absent)
          ? $self.onVerticalDragEnd
          : onVerticalDragEnd as void Function(DragEventDetails)?,
      onVerticalDragCancel: identical(onVerticalDragCancel, $absent)
          ? $self.onVerticalDragCancel
          : onVerticalDragCancel as void Function(PointerEvent)?,
      onHorizontalDragStart: identical(onHorizontalDragStart, $absent)
          ? $self.onHorizontalDragStart
          : onHorizontalDragStart as void Function(DragEventDetails)?,
      onHorizontalDragUpdate: identical(onHorizontalDragUpdate, $absent)
          ? $self.onHorizontalDragUpdate
          : onHorizontalDragUpdate as void Function(DragEventDetails)?,
      onHorizontalDragEnd: identical(onHorizontalDragEnd, $absent)
          ? $self.onHorizontalDragEnd
          : onHorizontalDragEnd as void Function(DragEventDetails)?,
      onHorizontalDragCancel: identical(onHorizontalDragCancel, $absent)
          ? $self.onHorizontalDragCancel
          : onHorizontalDragCancel as void Function(PointerEvent)?,
      onScaleStart: identical(onScaleStart, $absent)
          ? $self.onScaleStart
          : onScaleStart as void Function(ScaleEventDetails)?,
      onScaleUpdate: identical(onScaleUpdate, $absent)
          ? $self.onScaleUpdate
          : onScaleUpdate as void Function(ScaleEventDetails)?,
      onScaleEnd: identical(onScaleEnd, $absent) ? $self.onScaleEnd : onScaleEnd as void Function(ScaleEventDetails)?,
      onScaleCancel: identical(onScaleCancel, $absent)
          ? $self.onScaleCancel
          : onScaleCancel as void Function(PointerEvent)?,
      onRotationUpdate: identical(onRotationUpdate, $absent)
          ? $self.onRotationUpdate
          : onRotationUpdate as void Function(ScaleEventDetails)?,
      onKeyDown: identical(onKeyDown, $absent) ? $self.onKeyDown : onKeyDown as void Function(KeyEventDetails)?,
      onKeyRepeat: identical(onKeyRepeat, $absent) ? $self.onKeyRepeat : onKeyRepeat as void Function(KeyEventDetails)?,
      onKeyUp: identical(onKeyUp, $absent) ? $self.onKeyUp : onKeyUp as void Function(KeyEventDetails)?,
      onFocus: identical(onFocus, $absent) ? $self.onFocus : onFocus as void Function(FocusEventDetails)?,
      onBlur: identical(onBlur, $absent) ? $self.onBlur : onBlur as void Function(FocusEventDetails)?,
    );
  }

  @override
  Event merge(Event? other) {
    final $self = this as Event;
    if (other == null) return $self;
    final $config = other.config;

    return Event(
      config: $self.config == null ? $config : ($config == null ? $self.config : $self.config!.merge($config)),
      behavior: other.behavior,
      cursor: other.cursor ?? $self.cursor,
      onPointerEnter: other.onPointerEnter ?? $self.onPointerEnter,
      onPointerHover: other.onPointerHover ?? $self.onPointerHover,
      onPointerExit: other.onPointerExit ?? $self.onPointerExit,
      onPointerDown: other.onPointerDown ?? $self.onPointerDown,
      onPointerMove: other.onPointerMove ?? $self.onPointerMove,
      onPointerUp: other.onPointerUp ?? $self.onPointerUp,
      onPointerCancel: other.onPointerCancel ?? $self.onPointerCancel,
      onPointerPanZoomStart: other.onPointerPanZoomStart ?? $self.onPointerPanZoomStart,
      onPointerPanZoomUpdate: other.onPointerPanZoomUpdate ?? $self.onPointerPanZoomUpdate,
      onPointerPanZoomEnd: other.onPointerPanZoomEnd ?? $self.onPointerPanZoomEnd,
      onPointerSignal: other.onPointerSignal ?? $self.onPointerSignal,
      onTapDown: other.onTapDown ?? $self.onTapDown,
      onTapUp: other.onTapUp ?? $self.onTapUp,
      onTap: other.onTap ?? $self.onTap,
      onDoubleTap: other.onDoubleTap ?? $self.onDoubleTap,
      onDoubleTapDown: other.onDoubleTapDown ?? $self.onDoubleTapDown,
      onTripleTap: other.onTripleTap ?? $self.onTripleTap,
      onTripleTapDown: other.onTripleTapDown ?? $self.onTripleTapDown,
      onSecondaryTapDown: other.onSecondaryTapDown ?? $self.onSecondaryTapDown,
      onSecondaryTapUp: other.onSecondaryTapUp ?? $self.onSecondaryTapUp,
      onSecondaryTap: other.onSecondaryTap ?? $self.onSecondaryTap,
      onTertiaryTapDown: other.onTertiaryTapDown ?? $self.onTertiaryTapDown,
      onTertiaryTapUp: other.onTertiaryTapUp ?? $self.onTertiaryTapUp,
      onTertiaryTap: other.onTertiaryTap ?? $self.onTertiaryTap,
      onForwardTapDown: other.onForwardTapDown ?? $self.onForwardTapDown,
      onForwardTapUp: other.onForwardTapUp ?? $self.onForwardTapUp,
      onForwardTap: other.onForwardTap ?? $self.onForwardTap,
      onBackTapDown: other.onBackTapDown ?? $self.onBackTapDown,
      onBackTapUp: other.onBackTapUp ?? $self.onBackTapUp,
      onBackTap: other.onBackTap ?? $self.onBackTap,
      onLongPress: other.onLongPress ?? $self.onLongPress,
      onTapCancel: other.onTapCancel ?? $self.onTapCancel,
      onDragDown: other.onDragDown ?? $self.onDragDown,
      onDragStart: other.onDragStart ?? $self.onDragStart,
      onDragUpdate: other.onDragUpdate ?? $self.onDragUpdate,
      onDragEnd: other.onDragEnd ?? $self.onDragEnd,
      onDragCancel: other.onDragCancel ?? $self.onDragCancel,
      onVerticalDragStart: other.onVerticalDragStart ?? $self.onVerticalDragStart,
      onVerticalDragUpdate: other.onVerticalDragUpdate ?? $self.onVerticalDragUpdate,
      onVerticalDragEnd: other.onVerticalDragEnd ?? $self.onVerticalDragEnd,
      onVerticalDragCancel: other.onVerticalDragCancel ?? $self.onVerticalDragCancel,
      onHorizontalDragStart: other.onHorizontalDragStart ?? $self.onHorizontalDragStart,
      onHorizontalDragUpdate: other.onHorizontalDragUpdate ?? $self.onHorizontalDragUpdate,
      onHorizontalDragEnd: other.onHorizontalDragEnd ?? $self.onHorizontalDragEnd,
      onHorizontalDragCancel: other.onHorizontalDragCancel ?? $self.onHorizontalDragCancel,
      onScaleStart: other.onScaleStart ?? $self.onScaleStart,
      onScaleUpdate: other.onScaleUpdate ?? $self.onScaleUpdate,
      onScaleEnd: other.onScaleEnd ?? $self.onScaleEnd,
      onScaleCancel: other.onScaleCancel ?? $self.onScaleCancel,
      onRotationUpdate: other.onRotationUpdate ?? $self.onRotationUpdate,
      onKeyDown: other.onKeyDown ?? $self.onKeyDown,
      onKeyRepeat: other.onKeyRepeat ?? $self.onKeyRepeat,
      onKeyUp: other.onKeyUp ?? $self.onKeyUp,
      onFocus: other.onFocus ?? $self.onFocus,
      onBlur: other.onBlur ?? $self.onBlur,
    );
  }
}
