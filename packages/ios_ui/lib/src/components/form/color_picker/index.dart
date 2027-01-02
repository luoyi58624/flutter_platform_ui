import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/base_widgets.dart' show ButtonGroup, Slider, TokenExt, Input, SliderThemeData, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;

import '../../skin/index.dart';
import '../text_field/index.dart';

part 'color_plane.dart';

/// 挑选颜色的三种入口。切换入口不会清空当前颜色或不透明度。
enum IosColorPickerMode {
  /// 预设色块与灰阶。
  grid,

  /// 饱和度、明度和色相。
  spectrum,

  /// 独立的红、绿、蓝通道。
  sliders,
}

/// 取色器标题与读屏名称。
@immutable
class const IosColorPickerLabels({
  /// 三个入口的标题，默认中文。
  final String grid = '网格',
  final String spectrum = '光谱',
  final String sliders = '滑块',

  /// 各通道的读屏名称。
  final String hue = '色相',
  final String opacity = '不透明度',
  final String red = '红',
  final String green = '绿',
  final String blue = '蓝',
}) {
  /// 英文版本。
  const IosColorPickerLabels.english()
    : this(
        grid: 'Grid',
        spectrum: 'Spectrum',
        sliders: 'Sliders',
        hue: 'Hue',
        opacity: 'Opacity',
        red: 'Red',
        green: 'Green',
        blue: 'Blue',
      );
}

/// 内嵌取色面板。支持色块、二维光谱、RGB 滑块和六位十六进制输入。
/// 需要确认再写入表单时，可改用 IosColorWell 的面板会话。
///
/// [value] 和 [modelValue] 不能同时使用。未指定时从蓝色开始。
class const IosColorPicker({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 初次展示的调色方式。
  final IosColorPickerMode initialMode = .grid,

  /// 关闭后不显示透明度滑块，所选颜色始终不透明。
  final bool supportsOpacity = true,

  /// 禁止所有编辑，不影响从外部更新颜色。
  final bool disabled = false,

  /// 标题和读屏文字。
  final IosColorPickerLabels labels = const .new(),

  /// 网格或光谱的键盘焦点。切到 RGB 模式后改由各滑块管理焦点。
  final FocusNode? planeFocusNode,
}) extends ModelValue<Color> {
  @override
  State<IosColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<IosColorPicker> with ModelValueMixin<IosColorPicker, Color> {
  late IosColorPickerMode _mode = widget.initialMode;
  late final _code = ValueNotifier(value.toHex(hasLeading: false).toUpperCase());
  late double _hue = HSVColor.fromColor(value).hue;
  late double _saturation = HSVColor.fromColor(value).saturation;
  bool _syncing = false;

  @override
  Color get defaultValue => const .new(0xff007aff);

  Color get _color => widget.supportsOpacity ? value : value.withValues(alpha: 1);

  /// 灰色没有唯一色相，黑色没有唯一饱和度。保留上次使用的坐标，便于下一次反向拖出。
  HSVColor get _hsv => HSVColor.fromColor(_color).withHue(_hue).withSaturation(_saturation);

  @override
  void didChangeValue(Color previous) {
    final next = HSVColor.fromColor(value);
    if (next.saturation > 0 && !(next.hue == 0 && _hue == 360)) _hue = next.hue;
    if (next.value > 0) _saturation = next.saturation;
    _syncText();
  }

  void _syncText() {
    final code = value.toHex(hasLeading: false).toUpperCase();
    if (_code.value == code) return;
    _syncing = true;
    try {
      _code.value = code;
    } finally {
      _syncing = false;
    }
  }

  void _edit(String raw) {
    if (_syncing || widget.disabled || raw.length != 6) return;
    final rgb = ColorExt.tryParseHex(raw);
    if (rgb == null) return;
    setValue(rgb.withValues(alpha: _color.a));
    if (widget.value != null) {
      // 只核对完整色码，不覆盖同一帧内继续编辑的草稿。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _code.value == raw) _syncText();
      });
    }
  }

  void _setHsv(HSVColor next) {
    if (widget.disabled) return;
    final color = next.toColor();
    // 受控颜色的色相和饱和度随回传更新。灰度等颜色不变的操作仍可记录隐藏通道。
    if (widget.value != null && color != value) return setValue(color);
    setState(() {
      _hue = next.hue;
      _saturation = next.saturation;
    });
    setValue(color);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Widget _channel(
    String text,
    String label,
    double amount,
    double max,
    List<Color> ramp,
    ValueChanged<double> change,
  ) => Row(
    children: [
      SizedBox(
        width: 20,
        child: Div(
          style: const .new(fontSize: 13, fontWeight: .w600),
          child: text,
        ),
      ),
      Expanded(
        child: Slider<double>(
          value: amount,
          max: max,
          step: 1,
          disabled: widget.disabled,
          style: .new(
            vars: {
              Tokens.slider: SliderThemeData(
                trackHeight: 14,
                // 仅替换渐变色带，端点和拖动反馈沿用当前平台。
                builder: (context, state) {
                  final base = state.buildDefaultStyle();
                  return .new(
                    style: base.style,
                    thumbSize: base.thumbSize,
                    thumbBuilder: base.thumbBuilder,
                    rail: CustomPaint(painter: _ChannelRamp(ramp, Directionality.of(context) == .rtl)),
                  );
                },
              ),
            },
          ),
          valueLabelFormat: (v, _) => '$label ${v.round()}',
          onChanged: change,
        ),
      ),
      SizedBox(
        width: 38,
        child: Div(
          style: const .new(fontSize: 12, alignment: .centerRight),
          child: '${amount.round()}',
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final labels = widget.labels;
    final color = _color;
    final opaque = color.withValues(alpha: 1);
    final hsv = _hsv;
    Widget title(String text) => FittedBox(
      fit: .scaleDown,
      child: Div(child: text),
    );
    return Column(
      mainAxisSize: .min,
      children: [
        ButtonGroup<IosColorPickerMode>.single(
          block: true,
          value: _mode,
          disabled: widget.disabled,
          children: [
            .new(value: IosColorPickerMode.grid, label: title(labels.grid)),
            .new(value: IosColorPickerMode.spectrum, label: title(labels.spectrum)),
            .new(value: IosColorPickerMode.sliders, label: title(labels.sliders)),
          ],
          onChanged: (mode) {
            setState(() => _mode = mode);
          },
        ),
        const SizedBox(height: 14),
        if (_mode == .sliders) ...[
          _channel('R', labels.red, color.r * 255, 255, [
            opaque.withValues(red: 0),
            opaque.withValues(red: 1),
          ], (v) => setValue(color.withValues(red: v / 255))),
          _channel('G', labels.green, color.g * 255, 255, [
            opaque.withValues(green: 0),
            opaque.withValues(green: 1),
          ], (v) => setValue(color.withValues(green: v / 255))),
          _channel('B', labels.blue, color.b * 255, 255, [
            opaque.withValues(blue: 0),
            opaque.withValues(blue: 1),
          ], (v) => setValue(color.withValues(blue: v / 255))),
        ] else ...[
          _ColorPlane(
            key: ValueKey(_mode),
            grid: _mode == .grid,
            disabled: widget.disabled,
            focusNode: widget.planeFocusNode,
            label: _mode == .grid ? labels.grid : labels.spectrum,
            color: color,
            hsv: hsv,
            onColor: setValue,
            onHsv: _setHsv,
          ),
          if (_mode == .spectrum)
            _channel('H', labels.hue, hsv.hue, 360, _ChannelRamp.hues, (hue) => _setHsv(_hsv.withHue(hue))),
        ],
        if (widget.supportsOpacity)
          _channel('%', labels.opacity, color.a * 100, 100, [
            color.withValues(alpha: 0),
            opaque,
          ], (v) => setValue(color.withValues(alpha: v / 100))),
        const SizedBox(height: 10),
        Row(
          spacing: 12,
          children: [
            ColorSample(color: color, diameter: 38),
            Expanded(
              child: Input(
                modelValue: _code,
                disabled: widget.disabled,
                themeData: IosInputThemeData(prefix: '#'),
                inputConfiguration: const .new(autocorrect: false, inputAction: .done),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-fA-F0-9]')),
                  LengthLimitingTextInputFormatter(6),
                ],
                onChanged: _edit,
                onSubmitted: (_) => _syncText(),
                onBlur: (_) => _syncText(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 色井和取色面板共用的透明底样本。可选的色环仅用于可打开面板的入口。
class const ColorSample({
  super.key,
  required final Color color,
  required final double diameter,
  final bool ring = false,
}) extends StatelessWidget {
  this : assert(diameter > 0 && diameter < double.infinity);

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: .square(diameter), painter: _SamplePainter(color, ring, Div.of(context).bgColor));
}

class const _SamplePainter(final Color color, final bool ring, final Color background) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = size.shortestSide / 2;
    final center = rect.center;
    final paint = Paint();
    if (ring) {
      paint.shader = ui.Gradient.sweep(
        center,
        const [
          .new(0xffff375f),
          .new(0xffff9500),
          .new(0xffffde00),
          .new(0xff32d74b),
          .new(0xff64d2ff),
          .new(0xff0a84ff),
          .new(0xffbf5af2),
          .new(0xffff375f),
        ],
        const [0, 1 / 7, 2 / 7, 3 / 7, 4 / 7, 5 / 7, 6 / 7, 1],
      );
      canvas.drawCircle(center, radius, paint);
      paint
        ..shader = null
        ..color = background;
      canvas.drawCircle(center, radius * .81, paint);
    }
    final area = Rect.fromCircle(center: center, radius: ring ? radius * .70 : radius);
    canvas.save();
    canvas.clipPath(Path()..addOval(area));
    if (color.a < 1) _ChannelRamp.paintChecks(canvas, rect);
    canvas.drawRect(rect, paint..color = color);
    canvas.restore();
    canvas.drawOval(
      area,
      paint
        ..style = .stroke
        ..strokeWidth = .6
        ..color = const .new(0x30000000),
    );
  }

  @override
  bool shouldRepaint(_SamplePainter old) => old.color != color || old.ring != ring || old.background != background;
}
