import 'package:flutter/gestures.dart'
    show kBackMouseButton, kForwardMouseButton, kPrimaryButton, kSecondaryButton, kTertiaryButton;

import '../../../../flutter_widgets.dart' show Axis;
import '../../../events/event.dart' show Event;

/// 普通不可变配置按身份弱缓存；子类可能动态提供回调，需逐次读取。
extension EventCapabilities on Event {
  static final _cache = Expando<EventShape>('Event shape');

  EventShape get shape => runtimeType == Event ? (_cache[this] ??= EventShape.compile(this)) : EventShape.compile(this);
}

/// 只描述声明了哪些回调，用于比较新旧监听和筛选手势候选。
/// 分组后每个整数最多用 16 位，Web 端也能直接比较。
extension type const EventShape._(({int raw, int taps, int buttons, int drags, int scales}) _bits) implements Object {
  static const none = EventShape._((raw: 0, taps: 0, buttons: 0, drags: 0, scales: 0));

  /// 每组最多四个监听，按声明顺序各占一位。
  static int _flags(Object? a, Object? b, [Object? c, Object? d]) =>
      (a == null ? 0 : 1) | (b == null ? 0 : 2) | (c == null ? 0 : 4) | (d == null ? 0 : 8);

  static const _longPress = 1 << 8;
  static const _dragDown = 1 << 12;

  /// 一次读取全部回调。相同位置的闭包被替换时，手势仍能沿用原来的监听结构。
  static EventShape compile(Event e) => EventShape._((
    raw:
        _flags(e.onPointerEnter, e.onPointerHover, e.onPointerExit, e.onPointerSignal) |
        _flags(e.onPointerDown, e.onPointerMove, e.onPointerUp, e.onPointerCancel) << 4 |
        _flags(e.onPointerPanZoomStart, e.onPointerPanZoomUpdate, e.onPointerPanZoomEnd, e.onFocus) << 8 |
        _flags(e.onKeyDown, e.onKeyRepeat, e.onKeyUp, e.onBlur) << 12,
    taps:
        _flags(e.onTapDown, e.onTapUp, e.onTap, e.onTapCancel) |
        _flags(e.onDoubleTapDown, e.onDoubleTap, e.onTripleTapDown, e.onTripleTap) << 4 |
        (e.onLongPress == null ? 0 : _longPress),
    buttons:
        _flags(e.onSecondaryTapDown, e.onSecondaryTapUp, e.onSecondaryTap) |
        _flags(e.onTertiaryTapDown, e.onTertiaryTapUp, e.onTertiaryTap) << 4 |
        _flags(e.onForwardTapDown, e.onForwardTapUp, e.onForwardTap) << 8 |
        _flags(e.onBackTapDown, e.onBackTapUp, e.onBackTap) << 12,
    drags:
        _flags(e.onDragStart, e.onDragUpdate, e.onDragEnd, e.onDragCancel) |
        _flags(e.onHorizontalDragStart, e.onHorizontalDragUpdate, e.onHorizontalDragEnd, e.onHorizontalDragCancel) <<
            4 |
        _flags(e.onVerticalDragStart, e.onVerticalDragUpdate, e.onVerticalDragEnd, e.onVerticalDragCancel) << 8 |
        (e.onDragDown == null ? 0 : _dragDown),
    scales:
        _flags(e.onScaleStart, e.onScaleUpdate, e.onScaleEnd, e.onScaleCancel) |
        (e.onRotationUpdate == null ? 0 : 0x10),
  ));

  bool get pointer => _bits.raw & 0x7ff != 0 || gesture;
  bool get isNotEmpty => _bits.raw != 0 || gesture;
  bool get gesture => _bits.taps != 0 || _bits.buttons != 0 || transform;
  bool get transform => _bits.drags != 0 || scale;
  bool get scale => _bits.scales != 0;

  /// 仅声明 onDragDown 的节点不参与起拖。自由拖拽承接两个轴向。
  bool get drag => _bits.drags & ~_dragDown != 0;
  bool get pan => _bits.drags & 0xf != 0;
  bool acceptsDrag(Axis axis) => pan || _bits.drags & (axis == Axis.horizontal ? 0xf0 : 0xf00) != 0;

  bool get longPressOnly => _bits.taps == _longPress;
  int get maxTaps => _bits.taps & 0xc0 != 0 ? 3 : (_bits.taps & 0x30 != 0 ? 2 : 1);

  bool wantsTap(int buttons) => switch (buttons) {
    kPrimaryButton => _bits.taps != 0,
    kSecondaryButton => _bits.buttons & 0xf != 0,
    kTertiaryButton => _bits.buttons & 0xf0 != 0,
    kForwardMouseButton => _bits.buttons & 0xf00 != 0,
    kBackMouseButton => _bits.buttons & 0xf000 != 0,
    _ => false,
  };

  /// 单独更换拖拽回调时保留点击历史。
  bool sameDiscrete(EventShape other) =>
      _bits.raw == other._bits.raw &&
      _bits.taps == other._bits.taps &&
      _bits.buttons == other._bits.buttons &&
      sameScale(other);

  bool sameScale(EventShape other) => _bits.scales == other._bits.scales;
}
