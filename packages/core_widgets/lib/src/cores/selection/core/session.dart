import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../events/event.dart';
import '../../div/event/index.dart';
import '../../scroll/viewport.dart' show ScrollViewport;
import 'backend.dart';
import 'core.dart';
import 'mouse_capture.dart' if (dart.library.js_interop) 'mouse_capture_web.dart';

export 'backend.dart';

part 'interaction.dart';

/// 值立即更新，构建期间只推迟通知，保证同帧最后一次写入生效。
class _SelectionSignal<T> extends ChangeNotifier implements ValueListenable<T> {
  _SelectionSignal(this._value);
  T _value;
  bool _scheduled = false;
  bool _disposed = false;
  @override
  T get value => _value;
  set value(T value) {
    if (_disposed || _value == value) return;
    _value = value;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks || phase == SchedulerPhase.midFrameMicrotasks) {
      if (_scheduled) return;
      _scheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _scheduled = false;
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 一次已按下的选择起手；锚点是内容端的数据，公共层不解释偏移。
class _SelectionPress(
  final SelectionSessionPolicy policy,
  final PointerDownEvent down,
  final SelectionHit hit,
  final bool precise,
  final bool extendFromAnchor,
  final bool startedSelected,
) {
  SelectionUnit unit = SelectionUnit.character;
  Object? anchor;
  bool applied = false;
  bool dragged = false;
  bool caretDrag = false;
  PointerEvent? firstMove;
  SelectionDragInfo dragAt(Offset global) =>
      (kind: caretDrag ? .caret : .longPress, side: null, globalPosition: global);
  SelectionActivation get activation => caretDrag ? .caretDrag : .range;
}

/// 文档与编辑器唯一的选择交互会话，拥有指针、滚动和句柄的完整生命周期。
class SelectionSession extends ChangeNotifier implements SelectionAutoScrollHost {
  SelectionSession(
    this.backend, {
    required this._policy,
    this.onActivate,
    this.onEventsChanged,
    int Function()? nowMicros,
  }) : _binding = backend.bindingIdentity {
    _autoScroll = SelectionAutoScrollController(this);
    _clock = nowMicros ?? () => DateTime.now().microsecondsSinceEpoch;
    backend.endpointsListenable.addListener(_geometryChanged);
    _geometryChanged();
  }

  static SelectionSession? _rangeOwner;

  final SelectionBackend backend;
  final _mouseCapture = SelectionMouseCapture();
  final void Function(SelectionActivation activation, SelectionHit? hit, PointerDeviceKind? kind)? onActivate;
  VoidCallback? onEventsChanged;
  late final SelectionAutoScrollController _autoScroll;
  late final int Function() _clock;
  _HandleDrag? _handle;
  SelectionSessionPolicy _policy;
  SelectionSessionPolicy get _dragPolicy => _handle?.policy ?? (_pointer == null ? null : _press?.policy) ?? _policy;
  Object _binding;
  _SelectionPress? _press;
  SelectionHit? _secondaryHit;
  int? _pointer;
  bool _dragging = false;
  bool _bodyAutoScrollActivated = false;
  VoidCallback? _stopBody;
  VoidCallback? _stopGlobal;
  bool _suspended = false;
  bool _disposed = false;
  bool _clearingSelection = false;
  bool _eventsScheduled = false;
  bool _resumeScheduled = false;
  int _generation = 0;
  int _menuSerial = 0;
  Offset? _lastGlobal;
  bool _handlesSwapped = false;
  bool _updatingHandleGeometry = false;
  final _endpoints = _SelectionSignal<SelectionEndpointsInfo?>(null);
  bool _contextMenuOpen = false;
  final Expando<PointerEvent> _tapStarts = Expando<PointerEvent>();
  final _dragInfo = _SelectionSignal<SelectionDragInfo?>(null);
  final _mobileChrome = _SelectionSignal(false);
  final _toolbarVisible = _SelectionSignal(false);
  final _scrollActivity = _SelectionSignal(false);
  final _menuRequest = _SelectionSignal<SelectionMenuRequest?>(null);
  final Set<Listenable> _geometryDependencies = HashSet.identity();
  Timer? _scrollQuiet;
  PointerEvent? _lastSignal;
  bool _lastSignalHandled = false;

  SelectionSessionPolicy get policy => _policy;
  set policy(SelectionSessionPolicy value) {
    if (_disposed || value.matches(_policy)) return;
    if (_policy.enableInteractiveSelection && !value.enableInteractiveSelection) cancel();
    _policy = value;
    _scheduleEventsChanged();
  }

  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable => _endpoints;
  ValueListenable<SelectionDragInfo?> get dragInfoListenable => _dragInfo;
  ValueListenable<bool> get mobileChromeListenable => _mobileChrome;
  ValueListenable<bool> get toolbarVisibleListenable => _toolbarVisible;
  ValueListenable<bool> get scrollActivityListenable => _scrollActivity;
  ValueListenable<SelectionMenuRequest?> get menuRequestListenable => _menuRequest;
  bool get mobileChrome => _mobileChrome.value;
  bool get toolbarVisible => _toolbarVisible.value;
  bool get isPointerDragging => _dragging;
  bool get isHandleDragInProgress => _handle != null;
  bool get handlesSwapped => _handlesSwapped;
  PointerDeviceKind? get activePointerKind => _handle?.kind ?? (_pointer == null ? null : _press?.down.kind);
  Offset? get lastGlobal => _lastGlobal;
  SelectionHit? get activeHit => _press?.hit;
  int? get activePointer => _handle?.pointer ?? _pointer;
  bool get _ready => attached && backend.enabled;
  bool get attached => !_suspended && backend.attached && !_disposed;
  bool get contextMenuOpen => _contextMenuOpen;
  set contextMenuOpen(bool value) {
    if (_contextMenuOpen == value || _disposed) return;
    _contextMenuOpen = value;
    _notify();
  }

  /// 只提供共同选择事件，业务键盘和自定义事件继续通过现有 Event 合并。
  Event get events => Event(
    config: EventConfig(
      // 选区点击立即定位或清空，双击、三击继续由同一序列识别。
      ignoreDoubleTapDelay: true,
      longPressDelay: _dragPolicy.longPressDelay,
      dragStartDistance: backend.supportsCaret ? null : _dragPolicy.dragThreshold,
      tapCancelDistance: _dragPolicy.tapCancelDistance,
    ),

    onPointerDown: _pointerDown,
    onPointerMove: _policy.enableInteractiveSelection && _policy.touchCaretDrag ? _touchMove : null,
    onPointerUp: _pointerUp,
    onPointerCancel: _pointerCancel,
    onTapDown: _tapDown,
    onTapUp: _tapUp,
    onTap: _tap,
    onTapCancel: _tapCancel,
    onDoubleTapDown: _policy.enableInteractiveSelection ? (event) => _unitDown(event, SelectionUnit.word) : null,
    onTripleTapDown: _policy.enableInteractiveSelection ? (event) => _unitDown(event, SelectionUnit.paragraph) : null,
    onDoubleTap: _policy.enableInteractiveSelection ? _unitComplete : null,
    onTripleTap: _policy.enableInteractiveSelection ? _unitComplete : null,
    onLongPress: _policy.enableInteractiveSelection ? _longPress : null,
    onDragDown: _policy.enableInteractiveSelection ? _dragDown : null,
    // 文档触摸拖动让给滚动；编辑器原事件宿主已有固定拖动分派合同。
    onDragStart:
        _policy.enableInteractiveSelection && (backend.supportsCaret || _pointer != null && _press?.precise == true)
        ? _dragStart
        : null,
    onSecondaryTapDown: _policy.useNativeContextMenu ? null : _secondaryDown,
    onSecondaryTapUp: _policy.useNativeContextMenu ? null : _secondaryUp,
    onPointerSignal: (details) {
      final event = details.originalEvent;
      if (event is PointerSignalEvent && _forwardSignal(event)) details.stopPropagation();
    },
  );

  static PointerEvent _original(PointerEvent event) => event.original ?? event;

  bool _precise(PointerDeviceKind kind, SelectionHit hit) {
    final explicit = _policy.precisePointerKinds;
    if (explicit != null) return explicit.contains(kind);
    for (final target in backend.scrollTargets(hit)) {
      final viewport = target.identity;
      if (viewport is ScrollViewport) return !viewport.effectiveContentDragDevices.contains(kind);
    }
    return !isTouchSelectionPointerKind(kind);
  }

  bool _scrolling(SelectionHit hit) => backend.scrollTargets(hit).any((target) => target.isScrolling);

  void _pointerDown(GestureDetails details) {
    final raw = details.pointerEvent;
    if (raw is! PointerDownEvent) return;
    if (!isPrimaryPointerDown(raw)) {
      if (_policy.useNativeContextMenu && raw.buttons == kSecondaryButton) {
        _secondaryDown(details);
        // 原生菜单由 DOM 打开，阻止外层自定义右键菜单再次接管本次输入。
        details.stopPropagation();
        return;
      }
      if (backend.hitTest(raw.position, secondary: true) == null) details.preserveFocus();
      return;
    }
    final event = _original(raw) as PointerDownEvent;
    if (!_ready || isHandleDragInProgress || _pointer != null) return;
    _generation++;
    _press = null;
    _secondaryHit = null;
    _handlesSwapped = false;
    _bodyAutoScrollActivated = false;
    final hit = backend.hitTest(event.position);
    if (hit == null || _scrolling(hit)) {
      details.preserveFocus();
      _scheduleEventsChanged();
      return;
    }
    final precise = _precise(event.kind, hit);
    // 激活回调可能立即请求焦点，使失焦前保留的范围重新可见；先固定本次按下的真实命中。
    final press = _SelectionPress(
      _policy,
      event,
      hit,
      precise,
      _policy.enableInteractiveSelection && precise && HardwareKeyboard.instance.isShiftPressed,
      hit.selectable && !backend.isCollapsed && backend.isPositionSelected(event.position),
    );
    _press = press;
    _pointer = event.pointer;
    _lastGlobal = event.position;
    if (event.kind == PointerDeviceKind.touch || !hit.selectable) details.preserveFocus();
    if (hit.selectable) {
      onActivate?.call(SelectionActivation.pointerDown, hit, event.kind);
      if (precise) {
        if (event.kind == PointerDeviceKind.mouse && _policy.enableInteractiveSelection) {
          _mouseCapture.capture(event.viewId, cancel);
        }
        hideChrome();
        _installBodyRoute();
      }
    }
    _scheduleEventsChanged();
  }

  void _tapDown(TapEventDetails details) {
    if (_pointer == null) _pointerDown(details);
    final press = _press;
    final event = details.pointerEvent;
    if (press == null || event == null || event.pointer != _pointer || !press.hit.selectable) return;
    press.anchor = backend.prepareSelection(
      press.hit,
      SelectionUnit.character,
      extendFromAnchor: press.extendFromAnchor,
    );
    if (!press.precise || press.anchor == null) return;
    final placeCaret = backend.supportsCaret
        ? backend.isCollapsed ||
              (_policy.placeCaretOutsideRangeOnMouseDown &&
                  press.down.kind == PointerDeviceKind.mouse &&
                  !press.startedSelected)
        : _policy.clearOnTapOutside && (backend.isCollapsed || !press.startedSelected);
    if (placeCaret || press.extendFromAnchor) {
      backend.applySelection(press.anchor!, event.position, initial: true, tap: true);
    }
  }

  void _pointerUp(GestureDetails details) {
    final event = details.pointerEvent;
    final press = _press;
    if (event == null || press == null || event.pointer != press.down.pointer) return;
    _tapStarts[_original(event)] = press.down;
  }

  void _tapUp(TapEventDetails details) {
    _pointerUp(details);
    final event = details.pointerEvent;
    if (event == null || event.pointer != _pointer || _dragging) return;
    _finishBody();
  }

  bool _matchesTap(TapEventDetails details, _SelectionPress press) {
    final event = details.pointerEvent;
    if (event == null || press.dragged) return false;
    final original = _original(event);
    return identical(original, press.down) || identical(_tapStarts[original], press.down);
  }

  void _tap(TapEventDetails details) {
    final press = _press;
    if (press == null || !_ready || !_matchesTap(details, press)) return;
    if (!press.hit.selectable) {
      if (press.hit.clearOnConfirmedTap) backend.clearSelection();
      return;
    }
    if (press.unit != SelectionUnit.character) return;
    final anchor = press.anchor;
    if (anchor == null || !_validAnchor(anchor)) return;
    if (backend.supportsCaret || _policy.clearOnTapOutside || press.extendFromAnchor) {
      backend.applySelection(
        anchor,
        press.precise ? press.down.position : details.globalPosition,
        initial: true,
        tap: true,
      );
      if (!identical(_press, press)) return;
    }
    onActivate?.call(SelectionActivation.caret, press.hit, press.down.kind);
    if (!press.precise && backend.supportsCaret) showChrome(toolbar: false);
    _finishBody();
  }

  void _tapCancel(PointerEvent? event) {
    final press = _press;
    if (press == null || event?.pointer != press.down.pointer) return;
    // 选区已接管，或精确指针暂时移出边界时，保留锚点直到原始指针结束。
    if (press.dragged || press.precise && event is PointerMoveEvent) return;
    press.anchor = null;
    _finishBody();
  }

  void _pointerCancel(PointerCancelEvent details) {
    if (details.pointer == _pointer) {
      _press = null;
      _finishBody();
    }
  }

  void _unitDown(TapEventDetails details, SelectionUnit unit) {
    final press = _press;
    // 触摸只通过长按创建范围；连击保留普通点击的光标定位与清除行为。
    if (press == null || !press.precise || !press.hit.selectable || details.pointerEvent == null || !_ready) {
      return;
    }
    press.unit = unit;
    press.anchor = backend.prepareSelection(press.hit, unit, extendFromAnchor: press.extendFromAnchor);
    press.applied = false;
    if (press.anchor != null) {
      press.applied = backend.applySelection(press.anchor!, details.globalPosition, initial: true, tap: false);
      details.stopPropagation();
    }
  }

  void _unitComplete(TapEventDetails details) {
    final press = _press;
    if (press == null || !press.precise || !_ready || !_matchesTap(details, press) || press.anchor == null) {
      return;
    }
    if (!press.applied) {
      press.applied = backend.applySelection(press.anchor!, details.globalPosition, initial: true, tap: false);
      if (!identical(_press, press)) return;
    }
    onActivate?.call(SelectionActivation.range, press.hit, press.down.kind);
    _finishBody();
  }

  void _longPress(LongPressEventDetails details) {
    final press = _press;
    if (press == null || press.precise || !press.hit.selectable || !_ready || _pointer == null) {
      details.preventDefault();
      return;
    }
    press.unit = _dragPolicy.longPressSelection == LongPressSelection.paragraph
        ? SelectionUnit.paragraph
        : SelectionUnit.word;
    press.anchor = backend.prepareSelection(press.hit, press.unit, extendFromAnchor: false);
    if (press.anchor == null && backend.supportsCaret) {
      // 空白不能选中最近的词，但编辑区仍需接管长按，定位并持续拖动插入光标。
      press.unit = SelectionUnit.character;
      press.anchor = backend.prepareSelection(press.hit, press.unit, extendFromAnchor: false);
      press.caretDrag = press.anchor != null;
    }
    if (press.anchor == null) {
      details.preventDefault();
      return;
    }
    // 认领可能同步触发 onTapCancel。
    press.dragged = true;
    if (!details.eagerGesture(cancelSelfTap: true) || !identical(_press, press)) return;
    details.stopPropagation();
    onActivate?.call(press.activation, press.hit, press.down.kind);
    press.applied = backend.applySelection(press.anchor!, press.down.position, initial: true, tap: press.caretDrag);
    if (!identical(_press, press)) return;
    showChrome();
    if (backend.isCollapsed && !press.caretDrag) return;
    _dragging = true;
    _lastGlobal = press.down.position;
    _installBodyRoute();
    _dragInfo.value = press.dragAt(press.down.position);
    if (_dragPolicy.longPressHaptics) unawaited(HapticFeedback.selectionClick());
    _notify();
  }

  void _dragDown(DragEventDetails details) {
    final press = _press;
    if (press?.precise == true && backend.supportsCaret && details.dragStartDistance == null) {
      details.setDragStartDistance(_dragPolicy.dragThreshold);
    }
  }

  void _dragStart(DragEventDetails details) {
    final press = _press;
    if (press == null || !press.precise || !press.hit.selectable || press.anchor == null || !_ready) {
      return;
    }
    _startBodyDrag(details, press);
  }

  void _touchMove(PointerEventDetails details) {
    final press = _press;
    if (press == null ||
        press.down.kind != PointerDeviceKind.touch ||
        details.pointer != _pointer ||
        details.buttons != press.down.buttons ||
        _dragging ||
        press.unit != SelectionUnit.character ||
        press.anchor == null ||
        !_ready ||
        !backend.isCollapsed) {
      return;
    }
    // 在点击候选取消之前判定横向起手，纵向起手继续交给原有滚动手势。
    final offset = details.globalPosition - press.down.position;
    final slop = _dragPolicy.tapCancelDistance ?? _dragPolicy.dragThreshold;
    if (offset.dx.abs() <= offset.dy.abs() || offset.distance <= slop) return;
    // 正文已有横向滚动空间时，原有触摸滚动负责这一方向。
    for (final target in backend.scrollTargets(press.hit)) {
      final position = target.position;
      if (position != null &&
          position.axis == Axis.horizontal &&
          position.hasContentDimensions &&
          position.maxScrollExtent > position.minScrollExtent &&
          position.physics.shouldAcceptUserOffset(position)) {
        return;
      }
    }
    press.caretDrag = true;
    _startBodyDrag(details, press);
  }

  void _startBodyDrag(GestureDetails details, _SelectionPress press) {
    // 认领可能同步触发 onTapCancel。
    press.dragged = true;
    if (!details.eagerGesture(cancelSelfTap: true) || !identical(_press, press)) return;
    details.stopPropagation();
    _dragging = true;
    onActivate?.call(press.activation, press.hit, press.down.kind);
    if (!_dragging || !identical(_press, press)) return;
    if (press.caretDrag) {
      showChrome(toolbar: false);
    } else {
      hideChrome();
    }
    // 精确指针在按下时已经订阅；起拖的这一笔由当前回调同步处理，不再从观察器重放。
    final move = details.pointerEvent;
    if (_stopBody != null && move is PointerMoveEvent) press.firstMove = _original(move);
    _installBodyRoute();
    _updateBody(details.globalPosition);
    _notify();
  }

  void _installBodyRoute() {
    final down = _press?.down;
    if (_stopBody != null || down == null || _pointer == null) return;
    _stopBody = EventEngin.observe(_bodyPointer, viewId: down.viewId, pointer: down.pointer);
    _startGlobalPointerRoute(down.viewId);
  }

  void _bodyPointer(PointerEvent event) {
    if (_disposed || event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      final first = _press?.firstMove;
      if (first != null) {
        _press?.firstMove = null;
        if (identical(first, _original(event))) return;
      }
      _updateBody(event.position);
    } else if (event is PointerUpEvent) {
      final press = _press;
      if (press != null) _tapStarts[_original(event)] = press.down;
      // 正文拖动光标以最后一次移动为准，抬手的坐标漂移会跨过字间边界。
      if (press?.caretDrag != true) _updateBody(event.position);
      _finishBody();
    } else if (event is PointerCancelEvent || event is PointerRemovedEvent) {
      _press = null;
      _finishBody();
    }
  }

  void _updateBody(Offset global) {
    final press = _press;
    if (!_dragging || isHandleDragInProgress || press?.anchor == null) return;
    if (!_validAnchor(press!.anchor!)) return;
    final moved = _lastGlobal != global;
    _lastGlobal = global;
    if (!attached) return;
    final generation = _generation;
    backend.applySelection(press.anchor!, global, initial: !press.applied, tap: press.caretDrag);
    if (_disposed || generation != _generation || !_dragging) return;
    press.applied = true;
    if (!press.precise) _dragInfo.value = press.dragAt(global);
    final distance = (global - press.down.position).distance;
    if (moved && distance >= _dragPolicy.longPressAutoScrollThreshold) _bodyAutoScrollActivated = true;
    _autoScroll.updateForDrag(global, activateAutoScroll: press.precise || _bodyAutoScrollActivated);
    backend.refreshGeometry();
  }

  void _finishBody() {
    _mouseCapture.release();
    _stopBody?.call();
    _stopBody = null;
    _pointer = null;
    _dragging = false;
    _bodyAutoScrollActivated = false;
    if (!isHandleDragInProgress) {
      _autoScroll.cancel();
      _stopGlobalPointerRoute();
      _dragInfo.value = null;
    }
    _scheduleEventsChanged();
    _notify();
  }

  void _secondaryDown(GestureDetails details) {
    if (!_ready || details.pointerEvent == null) return;
    final hit = backend.hitTest(details.globalPosition, secondary: true);
    _secondaryHit = hit;
    if (hit == null || !hit.selectable) {
      details.preserveFocus();
      return;
    }
    // 自绘菜单在抬起时出现，但外层弹窗可能在按下时就打开，命中可处理区域后先截断右键。
    if (!_policy.useNativeContextMenu && !(hit.menuAllowed ?? _policy.enableContextMenu)) {
      _secondaryHit = null;
      details.preserveFocus();
      return;
    }
    final handlesMenu = backend.supportsCaret || hit.menuOnSelection;
    if (!_policy.useNativeContextMenu && handlesMenu) details.stopPropagation();
    onActivate?.call(SelectionActivation.contextMenu, hit, details.pointerEvent?.kind);
    // 文档与浏览器一致：按下时在选区外才清空，抬起只负责打开菜单。
    if (!handlesMenu) {
      _secondaryHit = null;
      if (!backend.isCollapsed) clearSelection();
      return;
    }
    if (backend.supportsCaret && !backend.isPositionSelected(details.globalPosition)) {
      final anchor = backend.prepareSelection(hit, SelectionUnit.character, extendFromAnchor: false);
      if (anchor != null) backend.applySelection(anchor, details.globalPosition, initial: true, tap: true);
    }
  }

  void _secondaryUp(TapEventDetails details) {
    final hit = _secondaryHit;
    _secondaryHit = null;
    if (!attached) return;
    final kind = details.pointerEvent?.kind;
    if (hit != null && hit.selectable && (hit.menuAllowed ?? _policy.enableContextMenu)) {
      if (hit.menuSource != null) {
        final current = backend.hitTest(details.globalPosition, secondary: true);
        if (current == null || current.menuAllowed != true || current.menuSource != hit.menuSource) return;
        if (!backend.supportsCaret && !current.menuOnSelection) return;
      }
      _menuRequest.value = SelectionMenuRequest(
        id: ++_menuSerial,
        globalPosition: details.globalPosition,
        kind: kind,
        source: hit.menuSource,
      );
      details.stopPropagation();
      return;
    }
    // 未接管右键时，宿主根据当前位置决定是否提供自定义菜单。
    _menuRequest.value = SelectionMenuRequest(
      id: ++_menuSerial,
      globalPosition: details.globalPosition,
      selection: false,
      kind: kind,
    );
  }

  void showChrome({bool toolbar = true}) {
    _mobileChrome.value = true;
    _toolbarVisible.value = toolbar;
  }

  void hideChrome() {
    _mobileChrome.value = false;
    _toolbarVisible.value = false;
  }

  void hideToolbar() => _toolbarVisible.value = false;
  void toggleToolbar() => _toolbarVisible.value = !_toolbarVisible.value;

  /// 同步当前活动选区；编辑器的内部范围独立保存，文档选区仍互斥。
  void syncSelectionOwnership({required bool hasRange}) {
    if (_disposed) return;
    if (!hasRange) {
      if (identical(_rangeOwner, this)) _rangeOwner = null;
      return;
    }
    final previous = _rangeOwner;
    if (_clearingSelection || identical(previous, this)) return;
    // 先转交所有权。旧选区的清除回调可能立即建立另一个新的选区。
    _rangeOwner = this;
    if (previous?.backend.supportsCaret == true) {
      // 切换命令和附属控件的接收方，不得把另一个编辑器保存的替换范围折叠掉。
      previous!.cancel();
      previous.hideChrome();
    } else {
      previous?.clearSelection();
    }
  }

  void clearSelection() {
    if (_disposed || _clearingSelection) return;
    _clearingSelection = true;
    syncSelectionOwnership(hasRange: false);
    try {
      // 手势结束回调仍可能读取旧范围，清除前的同步不能重新抢占所有权。
      cancel();
      hideChrome();
    } finally {
      _clearingSelection = false;
    }
    if (!_disposed) backend.clearSelection();
  }

  /// 传入 [pointer] 时由会话跟踪移动与抬起；由句柄自身驱动时只需传入 [viewId] 以限定滚轮来源。
  void beginHandleDrag(SelectionHandleSide side, Offset global, {int? viewId, int? pointer, PointerDeviceKind? kind}) {
    if (!_ready || !_policy.enableInteractiveSelection) return;
    cancel(preserveHandleRoles: true);
    final anchor = backend.prepareHandle(side);
    if (anchor == null) return;
    _handle = _HandleDrag(this, anchor, side, global, kind ?? .touch, pointer, viewId);
    _toolbarVisible.value = !backend.isCollapsed;
    _lastGlobal = global;
    _dragInfo.value = (kind: .handle, side: side, globalPosition: global);
    _startGlobalPointerRoute(viewId);
    _autoScroll.updateForDrag(global);
    _notify();
  }

  void updateHandleDrag(Offset global) {
    if (_handle == null) return;
    _lastGlobal = global;
    _handle!.update(global);
  }

  /// 抬起和取消都以最后一次移动为准，不采用抬起坐标。
  void endHandleDrag() {
    final drag = _handle;
    if (drag == null) return;
    drag.flush();
    if (_handle != drag) return;
    drag.dispose();
    _handle = null;
    _autoScroll.cancel();
    _stopGlobalPointerRoute();
    backend.refreshGeometry();
    _dragInfo.value = null;
    _notify();
  }

  void _startGlobalPointerRoute(int? viewId) {
    if (!_disposed) _stopGlobal ??= EventEngin.observe(_globalPointer, viewId: viewId);
  }

  void _stopGlobalPointerRoute() {
    _stopGlobal?.call();
    _stopGlobal = null;
  }

  bool _forwardSignal(PointerSignalEvent event) {
    if (!attached || !isSelectionDragActive) return false;
    final original = _original(event);
    if (identical(original, _lastSignal)) return _lastSignalHandled;
    _lastSignal = original;
    return _lastSignalHandled = _autoScroll.dispatchPointerSignalToDragViewport(event);
  }

  void _globalPointer(PointerEvent event) {
    if (_disposed) return;
    if (event is PointerSignalEvent) {
      _forwardSignal(event);
    } else if (event is PointerRemovedEvent) {
      if (event.pointer == _pointer) {
        _press = null;
        _finishBody();
      }
      if (_handle?.pointer == event.pointer) endHandleDrag();
    }
  }

  @override
  bool get isSelectionDragActive => attached && (_dragging || isHandleDragInProgress);
  @override
  List<SelectionScrollTarget> get autoScrollTargets => backend.scrollTargets(activeHit);
  @override
  SelectionAutoScrollConfig get autoScrollConfig => isHandleDragInProgress || _press?.precise == false
      ? _dragPolicy.touchAutoScroll
      : _dragPolicy.mouseAutoScroll ?? SelectionAutoScrollConfig.documentMouse;
  @override
  Ticker createAutoScrollTicker(TickerCallback onTick) => Ticker(onTick);

  /// 正文滚动或进入有效起滚带时继续投影；静止的行间空白保留原端点。
  bool shouldProjectSelectionOutsideLine(Offset global) =>
      _syncingSelectionAfterScroll || _autoScroll.canScrollForDrag(global);

  bool _syncingSelectionAfterScroll = false;

  @override
  void syncSelectionAfterScrollDelta() {
    if (!attached) return;
    final previous = _syncingSelectionAfterScroll;
    _syncingSelectionAfterScroll = true;
    try {
      syncSelectionAfterLayout();
    } finally {
      _syncingSelectionAfterScroll = previous;
    }
  }

  /// 成员重新挂载后重放指针，沿用原来的行带规则；只有真实滚动才放开空白投影。
  void syncSelectionAfterLayout() {
    if (!attached) return;
    if (_handle case final handle?) {
      handle.flush();
      if (_lastGlobal case final global?) handle.apply(global, scrolling: true);
    } else if (_lastGlobal case final global?) {
      _updateBody(global);
    } else {
      backend.refreshGeometry();
    }
  }

  SelectionMagnifierFocus? magnifierLineGeometry() {
    final drag = _dragInfo.value;
    return drag == null ? null : backend.magnifierLineGeometry(drag.side);
  }

  void geometryChanged() => _geometryChanged();

  void _geometryChanged() {
    if (_disposed || !attached || _updatingHandleGeometry) return;
    _endpoints.value = backend.endpointsListenable.value;
    _syncPassiveScrollListeners();
  }

  void _syncPassiveScrollListeners() {
    final next = HashSet<Listenable>.identity();
    if (endpointsListenable.value != null) next.addAll(backend.geometryDependencies);
    for (final dependency in _geometryDependencies.toList(growable: false)) {
      if (!next.contains(dependency)) {
        dependency.removeListener(_scrollChanged);
        _geometryDependencies.remove(dependency);
      }
    }
    for (final dependency in next) {
      if (_geometryDependencies.add(dependency)) dependency.addListener(_scrollChanged);
    }
  }

  void _scrollChanged() {
    if (!attached) return;
    if (!isSelectionDragActive) {
      if (_pointer != null) {
        _press = null;
        _finishBody();
      }
      _scrollActivity.value = true;
      _scrollQuiet?.cancel();
      _scrollQuiet = Timer(const Duration(milliseconds: 300), () {
        _scrollQuiet = null;
        _scrollActivity.value = false;
      });
    }
    backend.refreshGeometry();
  }

  void _clearPassiveScrollListeners() {
    for (final dependency in _geometryDependencies) {
      dependency.removeListener(_scrollChanged);
    }
    _geometryDependencies.clear();
    _scrollQuiet?.cancel();
    _scrollQuiet = null;
    _scrollActivity.value = false;
  }

  bool _validAnchor(Object anchor) {
    if (backend.isAnchorValid(anchor)) return true;
    cancel();
    return false;
  }

  /// 内容身份或有效锚点失效时，所有公共驱动在同一个入口结束。
  void contentChanged() {
    _binding = backend.bindingIdentity;
    cancel();
    hideChrome();
    backend.refreshGeometry();
  }

  /// 同一绑定临时离树只暂停几何与滚动，保留 up/cancel 路由。
  void suspend() {
    if (_disposed) return;
    _suspended = true;
    contextMenuOpen = false;
    _menuRequest.value = null;
    _autoScroll.detach();
    _clearPassiveScrollListeners();
    _notify();
  }

  void attach() {
    if (_disposed) return;
    if (!identical(_binding, backend.bindingIdentity)) contentChanged();
    _suspended = false;
    final anchor = _handle?.anchor ?? (_dragging ? _press?.anchor : null);
    if (anchor != null) _validAnchor(anchor);
    _syncPassiveScrollListeners();
    _autoScroll.attach();
    if (!_resumeScheduled && _autoScroll.lastDragGlobalPosition == null && (_dragging || isHandleDragInProgress)) {
      _resumeScheduled = true;
      final generation = _generation;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _resumeScheduled = false;
        if (!_disposed && generation == _generation && isSelectionDragActive) syncSelectionAfterScrollDelta();
      });
    }
    backend.refreshGeometry();
    _notify();
  }

  void cancel({bool preserveHandleRoles = false}) {
    if (_disposed) return;
    contextMenuOpen = false;
    _menuRequest.value = null;
    cancelGesture(preserveHandleRoles: preserveHandleRoles);
  }

  /// 焦点移入右键菜单时结束手势，不撤销菜单及其绑定的选区。
  void cancelGesture({bool preserveHandleRoles = false}) {
    if (_disposed) return;
    _generation++;
    _handle?.dispose();
    _handle = null;
    _finishBody();
    _press = null;
    _secondaryHit = null;
    _lastGlobal = null;
    if (!preserveHandleRoles) _handlesSwapped = false;
    _dragInfo.value = null;
    _geometryChanged();
  }

  void _scheduleEventsChanged() {
    if (_disposed || _eventsScheduled) return;
    _eventsScheduled = true;
    scheduleMicrotask(() {
      _eventsScheduled = false;
      if (!_disposed) onEventsChanged?.call();
    });
  }

  bool get _duringBuild => switch (SchedulerBinding.instance.schedulerPhase) {
    SchedulerPhase.persistentCallbacks || SchedulerPhase.midFrameMicrotasks => true,
    _ => false,
  };

  void _notify() {
    if (_disposed) return;
    if (_duringBuild) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _clearingSelection = true;
    syncSelectionOwnership(hasRange: false);
    cancel();
    _clearPassiveScrollListeners();
    backend.endpointsListenable.removeListener(_geometryChanged);
    _disposed = true;
    _mouseCapture.dispose();
    _autoScroll.dispose();
    _endpoints.dispose();
    _dragInfo.dispose();
    _mobileChrome.dispose();
    _toolbarVisible.dispose();
    _scrollActivity.dispose();
    _menuRequest.dispose();
    super.dispose();
  }
}
