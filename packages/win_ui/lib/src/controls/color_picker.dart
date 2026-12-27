import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart' show Event;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../components.dart';
import '../windows/dialog.dart';
import 'button.dart';
import 'color_palette.dart';
import 'input.dart';
import 'number_box.dart';
import 'skin.dart';
import 'slider.dart';

/// Windows 自定义颜色。光谱、明度条、十六进制和 RGB 编辑的是同一份草稿。
/// 默认输出不透明的 sRGB。开启 [alpha] 后，十六进制使用 #AARRGGBB。
class const WinColorPicker({
  super.key,
  required final Color value,
  required final ValueChanged<Color> onChanged,
  final bool alpha = false,
  final ValueChanged<bool>? onValidityChanged,
}) extends StatefulWidget {
  /// 显式确认才返回颜色。Esc、取消和关闭均返回 null，不回写任何中间值。
  static Future<Color?> show(
    BuildContext context, {
    required Color initial,
    String title = '选择自定义颜色',
    bool alpha = false,
    String accept = '完成',
    String cancel = '取消',
  }) {
    Color draft = alpha ? initial : initial.withValues(alpha: 1);
    bool valid = true;
    return WinDialog.show<Color>(
      context,
      width: 424,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => WinFluent(
          child: WinDialog(
            title: title,
            actions: [
              WinButton(
                primary: true,
                disabled: !valid,
                onTap: valid ? (_) => Navigator.pop(context, draft) : null,
                child: accept,
              ),
              WinButton(onTap: (_) => Navigator.pop(context), child: cancel),
            ],
            child: WinColorPicker(
              value: draft,
              alpha: alpha,
              onChanged: (v) => set(() => draft = v),
              onValidityChanged: (v) => set(() => valid = v),
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<WinColorPicker> createState() => _ColorState();
}

class _ColorState extends State<WinColorPicker> {
  late HSVColor _hsv;
  final _hex = ValueNotifier('');
  final _spectrum = FocusNode(debugLabel: '色相与饱和度');
  final _channels = List.generate(3, (_) => ValueNotifier<num?>(null));
  bool _updating = false;
  bool _valid = true;
  Color get color => _hsv.toColor();
  String get _code => WinColorPalette.hex(color, alpha: widget.alpha);
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _hsv = HSVColor.fromColor(widget.alpha ? widget.value : widget.value.withValues(alpha: 1));
    _sync();
  }

  @override
  void didUpdateWidget(WinColorPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.alpha != oldWidget.alpha ||
        widget.value != oldWidget.value && color.toARGB32() != widget.value.toARGB32()) {
      _load();
      if (!_valid) {
        _valid = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _valid) widget.onValidityChanged?.call(true);
        });
      }
    }
  }

  @override
  void dispose() {
    _spectrum.dispose();
    _hex.dispose();
    for (final channel in _channels) {
      channel.dispose();
    }
    super.dispose();
  }

  /// 只向其他编辑源同步。避免把失焦前的空值、前导零或小写十六进制草稿改写成旧颜色。
  void _sync({bool fromHex = false, int? fromChannel}) {
    _updating = true;
    try {
      if (!fromHex) _hex.value = _code;
      final value = color.toARGB32();
      for (var i = 0; i < 3; i++) {
        if (i != fromChannel) _channels[i].value = (value >> (16 - 8 * i)) & 255;
      }
    } finally {
      _updating = false;
    }
  }

  void _validation(bool valid) {
    if (_valid == valid) return;
    setState(() => _valid = valid);
    widget.onValidityChanged?.call(valid);
  }

  void _select(HSVColor value, {bool fromHex = false, int? fromChannel}) {
    if (_updating) return;
    final previous = color.toARGB32();
    setState(() => _hsv = value);
    _sync(fromHex: fromHex, fromChannel: fromChannel);
    _validation(true);
    if (previous != color.toARGB32()) widget.onChanged(color);
  }

  void _parseHex(String text) {
    if (_updating) return;
    final raw = text.trim().replaceFirst(RegExp('^#'), '');
    if (raw.length != (widget.alpha ? 8 : 6) || !RegExp(r'^[a-fA-F0-9]+$').hasMatch(raw)) {
      _validation(false);
      return;
    }
    final argb = int.parse(raw, radix: 16) | (widget.alpha ? 0 : 0xff000000);
    _select(HSVColor.fromColor(Color(argb)), fromHex: true);
  }

  void _channel(int index, num? value) {
    if (_updating) return;
    if (value == null || value != value.round() || value < 0 || value > 255) {
      _validation(false);
      return;
    }
    final shift = 16 - index * 8;
    final argb = (color.toARGB32() & ~(255 << shift)) | (value.round() << shift);
    _select(HSVColor.fromColor(Color(argb)), fromChannel: index);
  }

  KeyEventResult _arrows(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final step = HardwareKeyboard.instance.isShiftPressed ? 10.0 : 1.0;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => _hsv.withHue((_hsv.hue + step) % 360),
      LogicalKeyboardKey.arrowLeft => _hsv.withHue((_hsv.hue - step) % 360),
      LogicalKeyboardKey.arrowUp => _hsv.withSaturation((_hsv.saturation + step / 100).clamp(0, 1)),
      LogicalKeyboardKey.arrowDown => _hsv.withSaturation((_hsv.saturation - step / 100).clamp(0, 1)),
      _ => null,
    };
    if (next == null) return .ignored;
    _select(next);
    return .handled;
  }

  Widget _plane(ControlSkin skin) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth.isFinite ? box.maxWidth : 340.0;
      final height = (width * .49).clamp(115.0, 190.0);
      void pick(Offset at) {
        if (width <= 0) return;
        _spectrum.requestFocus();
        _select(_hsv.withHue((at.dx / width).clamp(0.0, 1.0) * 360).withSaturation((1 - at.dy / height).clamp(0, 1)));
      }

      return Semantics(
        label: '色相与饱和度',
        value: '${_hsv.hue.round()}°，${(_hsv.saturation * 100).round()}%',
        hint: '左右键调整色相，上下键调整饱和度',
        child: Focus(
          focusNode: _spectrum,
          onKeyEvent: _arrows,
          onFocusChange: (_) {
            if (mounted) setState(() {});
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.precise,
            child: Div(
              event: Event(
                onTap: (e) => pick(e.localPosition),
                onDragStart: (e) => pick(e.localPosition),
                onDragUpdate: (e) => pick(e.localPosition),
              ),
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  fit: StackFit.expand,
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xffff0000),
                            Color(0xffffff00),
                            Color(0xff00ff00),
                            Color(0xff00ffff),
                            Color(0xff0000ff),
                            Color(0xffff00ff),
                            Color(0xffff0000),
                          ],
                        ),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00ffffff), Color(0xffffffff)],
                        ),
                      ),
                    ),
                    ColoredBox(color: const Color(0xff000000).withValues(alpha: 1 - _hsv.value)),
                    if (_spectrum.hasFocus)
                      DecoratedBox(
                        decoration: BoxDecoration(border: Border.all(color: skin.ink, width: 2)),
                      ),
                    Positioned(
                      left: (_hsv.hue / 360 * width - 7).clamp(0.0, math.max(0.0, width - 14)),
                      top: ((1 - _hsv.saturation) * height - 7).clamp(0.0, math.max(0.0, height - 14)),
                      width: 14,
                      height: 14,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(width: 2, color: const Color(0xffffffff)),
                          boxShadow: const [
                            BoxShadow(color: Color(0x88000000), blurRadius: 3, blurStyle: BlurStyle.outer),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _plane(skin),
        const SizedBox(height: 8),
        Semantics(
          label: '亮度',
          child: WinSlider(
            value: _hsv.value * 100,
            step: 1,
            color: _hsv.withAlpha(1).withValue(1).toColor(),
            onChanged: (v) => _select(_hsv.withValue(v / 100)),
          ),
        ),
        if (widget.alpha)
          Semantics(
            label: '不透明度',
            child: WinSlider(value: _hsv.alpha * 100, step: 1, onChanged: (v) => _select(_hsv.withAlpha(v / 100))),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            SizedBox(width: 56, height: 34, child: CustomPaint(painter: _Sample(color, skin.edge))),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                label: '十六进制',
                child: WinInput(
                  modelValue: _hex,
                  placeholder: widget.alpha ? '#AARRGGBB' : '#RRGGBB',
                  error: !_valid,
                  onChanged: _parseHex,
                  onSubmitted: (_) {
                    if (_valid) _sync();
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth < 235 ? box.maxWidth : (box.maxWidth - 16) / 3;
            return Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < 3; i++)
                  SizedBox(
                    width: width,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(const ['红', '绿', '蓝'][i]),
                        const SizedBox(height: 5),
                        WinNumberBox(
                          modelValue: _channels[i],
                          min: 0,
                          max: 255,
                          precision: 0,
                          onChanged: (v) => _channel(i, v),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        if (!_valid)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '请输入 ${widget.alpha ? 8 : 6} 位十六进制颜色，或 0 到 255 的 RGB 值。',
              style: TextStyle(color: Color(skin.dark ? 0xffff9999 : 0xffb91e12)),
            ),
          ),
      ],
    );
  }
}

class _Sample extends CustomPainter {
  const _Sample(this.color, this.edge);
  final Color color, edge;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final rect = Offset.zero & size;
    if (color.a < 1) {
      canvas.save();
      canvas.clipRect(rect);
      for (int y = 0; y < size.height; y += 6) {
        for (int x = 0; x < size.width; x += 6) {
          paint.color = Color((x + y) % 12 == 0 ? 0xffffffff : 0xffc2c2c2);
          canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 6, 6), paint);
        }
      }
      canvas.restore();
    }
    canvas.drawRect(rect, paint..color = color);
    canvas.drawRect(
      rect.deflate(.5),
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_Sample oldDelegate) => color != oldDelegate.color || edge != oldDelegate.edge;
}
