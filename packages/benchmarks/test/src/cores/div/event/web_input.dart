import 'dart:convert';
import 'dart:js_interop';

import 'package:core_widgets/cores.dart' show Div, EventEngin;
import 'package:core_widgets/event.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

@JS('eventState')
external set _state(JSString value);

/// 不从 binding 注入，保留 DOM → Web 引擎 → Flutter → EventEngin 的完整输入链路。
void main() {
  final binding = EventEngin.ensureInitialized();
  final events = <Object>[];
  void record(Object value) {
    events.add(value);
    _state = jsonEncode(events).toJS;
  }

  FlutterError.onError = (error) => record(error.toString());
  Widget region(bool left) => Expanded(
    child: Div(
      event: Event(
        config: left ? null : const EventConfig(tapCancelDistance: 12),
        onTap: (_) => record('tap'),
        onSecondaryTap: left ? (_) => record('secondary') : null,
        onHorizontalDragStart: (e) => record(['start', e.delta.dx]),
        onHorizontalDragUpdate: (e) => record(['child', e.consumePrimaryDelta(.horizontal, e.delta.dx / 2)]),
        onHorizontalDragEnd: (_) => record('child.end'),
        onPointerSignal: (e) {
          if (e.originalEvent case PointerScaleEvent(:final scale)) {
            record(['scale', scale]);
            return;
          }
          if (e.originalEvent is! PointerScrollEvent) return;
          switch (e.globalX ~/ 200) {
            case 0:
              e.consumeAllDelta();
            case 1:
              e.consumePrimaryDelta(.vertical, e.delta.dy / 2);
            case 2:
              e.stopPropagation();
            case 3:
              e.preventDefault();
          }
          record(['wheel', e.delta.dy, e.remainingDelta.dy]);
        },
      ),
    ),
  );

  runApp(
    EventEngin.root(
      child: Directionality(
        textDirection: .ltr,
        child: Div(
          event: Event(
            onHorizontalDragUpdate: (e) => record(['parent', e.consumeAllDelta().dx]),
            onHorizontalDragEnd: (_) => record('parent.end'),
          ),
          child: Row(crossAxisAlignment: .stretch, children: [region(true), region(false)]),
        ),
      ),
    ),
  );
  binding.addPostFrameCallback((_) => record('ready'));
}
