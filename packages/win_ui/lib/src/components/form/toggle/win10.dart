part of 'index.dart';

/// Win10 桌面和 Fluent 共用开关行为，标记按各自的密度绘制。
extension on _Face {
  Widget _nativeOption(bool? checked, bool radio, bool disabled, bool down, bool hot) {
    final large = dpi >= 1.5;
    // Win10 在 144 DPI 切到第二档图案。超过 200% 不再缩小逻辑尺寸，避免高倍率下难以辨认。
    final scale = dpi.clamp(1.0, 2.0);
    final side = (large ? 20 : 13) / scale;
    final edge = disabled
        ? Color(skin.dark ? 0xff666666 : 0xffcccccc)
        : down
        ? skin.downEdge
        : hot
        ? skin.hotEdge
        : Color(skin.dark ? 0xffdddddd : 0xff333333);
    return _content(
      CustomPaint(
        // 偶数高的命中行居中奇数图案时，余下的一像素留在下方，圆边不落在半像素上。
        size: .new(side, large ? side : 14 / scale),
        painter: _ClassicMark(
          checked,
          radio,
          large,
          edge,
          down ? skin.downFill : skin.paper,
          disabled && !skin.dark && checked == true && !radio ? const .new(0xffbcbcbc) : edge,
        ),
      ),
      gap: (3.5 * dpi).floor() / dpi,
    );
  }

  Widget _win10Option(bool? checked, bool radio, bool disabled, bool down, bool hot) {
    final active = checked != false;
    final selected = active && !radio;
    final fluent = skin.fluent;
    final neutral = skin.contrast ? skin.ink : Color(skin.dark ? 0xffd2d2d2 : 0xff333333);
    final Color border;
    if (disabled) {
      border = skin.muted;
    } else if (down || hot && fluent) {
      border = skin.ink;
    } else if (active || hot || down) {
      border = skin.stroke;
    } else {
      border = neutral;
    }
    final paper = disabled
        ? (selected ? skin.muted : skin.paper)
        : down
        ? skin.ink
        : selected
        ? skin.accent
        : const Color(0x00000000);
    return _mark(
      checked,
      radio,
      .new(
        width: fluent ? 20 : 13,
        height: fluent ? 20 : 13,
        alignment: .center,
        borderRadius: .circular(radio ? 10 : 0),
        border: .all(borderColor: border, borderWidth: fluent || skin.contrast ? 2 : 1),
        bgColor: paper,
      ),
      disabled
          ? skin.muted
          : down
          ? skin.paper
          : skin.ink,
      disabled || down ? skin.paper : skin.onAccent,
    );
  }

  _SwitchFace _win10Switch(_TrackState state) {
    final on = state.on;
    final neutral = skin.contrast || state.hover ? skin.ink : Color(skin.dark ? 0xffcccccc : 0xff333333);
    final Color fill, edge, knob;
    if (state.disabled) {
      edge = skin.muted;
      fill = on ? edge : const .new(0x00000000);
      knob = on ? skin.paper : edge;
    } else if (state.down) {
      fill = edge = skin.ink;
      knob = skin.paper;
    } else if (on) {
      fill = skin.contrast ? skin.stroke : skin.accent;
      edge = state.hover || skin.contrast ? skin.ink : skin.stroke;
      knob = skin.contrast ? skin.foregroundFor(fill) : skin.onAccent;
    } else {
      edge = knob = neutral;
      fill = const .new(0x00000000);
    }
    return (
      track: .new(
        width: _width,
        height: skin.fluent ? 20 : 22,
        padding: .symmetric(horizontal: _inset),
        bgColor: fill,
        borderRadius: .circular(11),
        border: .all(borderColor: edge, borderWidth: 2),
        transition: state.motion ? ControlSkin.transition : null,
        opacity: state.loading && !skin.contrast ? .6 : 1,
        cursor: state.loading ? SystemMouseCursors.progress : null,
      ),
      thumb: .new(width: _thumb, height: skin.fluent ? 10 : 14, bgColor: knob, borderRadius: .circular(7)),
    );
  }
}

/// 同一画布绘制边框和内部标记，切换选中状态不再增删用于勾、圆点的子渲染对象。
class _ClassicMark extends CustomPainter {
  const _ClassicMark(this.checked, this.radio, this.large, this.edge, this.paper, this.ink);

  final bool? checked;
  final bool radio, large;
  final Color edge, paper, ink;

  // 两档勾线的转角和端点都落在原生图案内部，不能用线性缩放把 13 等比放大到 20。
  static final _smallTick = Path()
    ..moveTo(1.8, 6.2)
    ..lineTo(5, 9.4)
    ..lineTo(11.2, 3.2);
  static final _largeTick = Path()
    ..moveTo(3.1, 9.85)
    ..lineTo(8, 14.75)
    ..lineTo(17.05, 5.7);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final side = large ? 20.0 : 13.0;
    final center = Offset(side / 2, side / 2);
    final paint = Paint()..color = paper;
    canvas.save();
    canvas.scale(size.width / side, size.height / (large ? side : 14));
    if (radio) {
      canvas.drawCircle(center, side / 2, paint);
      canvas.drawCircle(
        center,
        (side - 1) / 2,
        paint
          ..color = edge
          ..style = .stroke
          ..strokeWidth = 1,
      );
      if (checked == true) {
        canvas.drawCircle(
          center,
          large ? 5 : 3.5,
          paint
            ..color = ink
            ..style = .fill,
        );
      }
    } else {
      final rect = Rect.fromLTWH(0, 0, side, side);
      canvas.drawRect(
        rect,
        paint
          ..isAntiAlias = false
          ..color = edge,
      );
      canvas.drawRect(rect.deflate(1), paint..color = paper);
      if (checked == null) {
        canvas.drawRect(rect.deflate(large ? 5 : 3), paint..color = ink);
      } else if (checked == true) {
        canvas.drawPath(
          large ? _largeTick : _smallTick,
          paint
            ..isAntiAlias = true
            ..color = ink
            ..style = .stroke
            ..strokeWidth = large ? 2 : 1.4
            ..strokeJoin = .round,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClassicMark old) =>
      old.checked != checked ||
      old.radio != radio ||
      old.large != large ||
      old.edge != edge ||
      old.paper != paper ||
      old.ink != ink;
}
