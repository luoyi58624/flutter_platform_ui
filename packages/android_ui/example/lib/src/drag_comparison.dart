import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:flutter/gestures.dart' show GestureBinding, PointerMoveEvent;
import 'package:flutter/physics.dart' show FrictionSimulation;

import 'utils/resampling.dart';
import 'widgets/demo_imports.dart';

/// 局部开关只影响方块跟手阶段，两种模式共用原始释放速度与惯性曲线。
class DragComparisonPage extends StatefulWidget {
  const DragComparisonPage({super.key});
  @override
  State<DragComparisonPage> createState() => _DragComparisonPageState();
}

class _DragComparisonPageState extends State<DragComparisonPage> with SingleTickerProviderStateMixin {
  final _sampler = DragResampler();
  final _offset = ValueNotifier(Offset.zero);
  late final _inertia = AnimationController.unbounded(vsync: this)..addListener(_tick);
  bool _enabled = false;
  late BoxConstraints _bounds;
  Offset _origin = Offset.zero, _direction = Offset.zero;

  @override
  void dispose() {
    _inertia.dispose();
    _sampler.dispose();
    _offset.dispose();
    super.dispose();
  }

  Offset _clamp(Offset offset) => Offset(offset.dx.clamp(0, _bounds.maxWidth), offset.dy.clamp(0, _bounds.maxHeight));
  void _move(Offset delta) => _offset.value = _clamp(_offset.value + delta);

  /// 原始释放速度只进入一次摩擦模拟，不使用采样帧的速度替代真实速度。
  void _fling(DragEventDetails event) {
    final velocity = event.velocity.pixelsPerSecond;
    final speed = velocity.distance;
    if (speed == 0) return;
    _origin = _offset.value;
    _direction = velocity / speed;
    _inertia.animateWith(FrictionSimulation(.005, 0, speed, constantDeceleration: 100));
  }

  void _tick() {
    final next = _clamp(_origin + _direction * _inertia.value);
    if (_inertia.value > 0 && next == _offset.value) _inertia.stop();
    _offset.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final system = GestureBinding.instance.resamplingEnabled;
    return Scaffold(
      appBar: AndroidAppBar(
        title: system ? '系统重采样已开启' : '拖拽重采样',
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Div(
              semantics: .new(label: '拖拽重采样'),
              child: AndroidSwitch(
                value: _enabled && !system,
                disabled: system,
                onChanged: (value) => setState(() => _enabled = value),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(builder: _buildArea),
    );
  }

  Widget _buildArea(BuildContext context, BoxConstraints constraints) {
    final side = math.min(100.0, constraints.biggest.shortestSide);
    _bounds = BoxConstraints(maxWidth: constraints.maxWidth - side, maxHeight: constraints.maxHeight - side);
    return Div(
      key: ValueKey('drag-area'),
      style: .new(alignment: .topLeft),
      child: ValueListenableBuilder(
        valueListenable: _offset,
        builder: (_, offset, child) {
          final position = _clamp(offset);
          return Div(
            style: .new(transform: .translate(position.dx, position.dy)),
            child: child,
          );
        },
        child: Div(
          key: ValueKey('drag-block'),
          style: Style(width: side, height: side, bgColor: Color(0xff4caf50)),
          event: Event(
            config: EventConfig(dragStartDistance: 8),
            onDragDown: (_) {
              _inertia.stop();
              _offset.value = _clamp(_offset.value);
            },
            onDragStart: (event) {
              if (event.pointerEvent case final PointerMoveEvent move) _move(move.delta);
            },
            onDragUpdate: (event) => _move(event.delta),
            onDragEnd: _fling,
          ).resampleDrag(enabled: _enabled, controller: _sampler),
        ),
      ),
    );
  }
}
