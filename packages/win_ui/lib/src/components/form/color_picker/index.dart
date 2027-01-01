import 'package:core_widgets/base_widgets.dart'
    show Button, Components, Slider, Input, InputNumber, SliderThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';
import '../../../windows/dialog/index.dart';
import '../color_palette/index.dart';
import '../color_spectrum/index.dart';
import '../input/index.dart';
import '../../skin/index.dart';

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
              Button(
                type: .primary,
                disabled: !valid,
                onTap: valid ? (_) => Navigator.pop(context, draft) : null,
                child: accept,
              ),
              Button(onTap: (_) => Navigator.pop(context), child: cancel),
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
  static final _hexDigits = RegExp(r'^[a-fA-F0-9]+$');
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
    if (_updating || value == _hsv && _valid && !fromHex && fromChannel == null) return;
    final previous = color.toARGB32();
    setState(() => _hsv = value);
    _sync(fromHex: fromHex, fromChannel: fromChannel);
    _validation(true);
    if (previous != color.toARGB32()) widget.onChanged(color);
  }

  void _parseHex(String text) {
    if (_updating) return;
    final trimmed = text.trim();
    final raw = trimmed.startsWith('#') ? trimmed.substring(1) : trimmed;
    if (raw.length != (widget.alpha ? 8 : 6) || !_hexDigits.hasMatch(raw)) {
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

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final english = (Components.instance as WinComponents).labels == .english;
    return Column(
      crossAxisAlignment: .start,
      mainAxisSize: .min,
      children: [
        WinColorSpectrum(value: _hsv, onChanged: _select),
        const SizedBox(height: 8),
        Div(
          semantics: const .new(label: '亮度'),
          child: Slider<double>(
            value: _hsv.value * 100,
            step: 1,
            style: .new(vars: {Tokens.slider: SliderThemeData(color: _hsv.withAlpha(1).withValue(1).toColor())}),
            onChanged: (v) => _select(_hsv.withValue(v / 100)),
          ),
        ),
        if (widget.alpha)
          Div(
            semantics: const .new(label: '不透明度'),
            child: Slider<double>(value: _hsv.alpha * 100, step: 1, onChanged: (v) => _select(_hsv.withAlpha(v / 100))),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            SizedBox(width: 56, height: 34, child: CustomPaint(painter: _Sample(color, skin.edge))),
            const SizedBox(width: 12),
            Expanded(
              child: Div(
                semantics: const .new(label: '十六进制'),
                child: Input(
                  modelValue: _hex,
                  placeholder: widget.alpha ? '#AARRGGBB' : '#RRGGBB',
                  themeData: WinInputThemeData(error: !_valid),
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
                      mainAxisSize: .min,
                      crossAxisAlignment: .start,
                      children: [
                        Text(english ? 'RGB'[i] : const ['红', '绿', '蓝'][i]),
                        const SizedBox(height: 5),
                        InputNumber(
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
            padding: const .only(top: 8),
            child: Text(
              english
                  ? 'Enter ${widget.alpha ? 8 : 6} hex digits or RGB values from 0 to 255.'
                  : '请输入 ${widget.alpha ? 8 : 6} 位十六进制颜色，或 0 到 255 的 RGB 值。',
              style: .new(color: .new(skin.dark ? 0xffff9999 : 0xffb91e12)),
            ),
          ),
      ],
    );
  }
}

class const _Sample(final Color color, final Color edge) extends CustomPainter {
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
        ..style = .stroke
        ..strokeWidth = 1
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_Sample oldDelegate) => color != oldDelegate.color || edge != oldDelegate.edge;
}
