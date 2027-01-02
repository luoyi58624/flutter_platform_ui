import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 同一 HSV 值驱动光谱、三个通道和色样。明度归零后可以找回原有色相。
class const SpectrumSample({super.key}) extends StatefulWidget {
  @override
  State<SpectrumSample> createState() => _Colors();
}

class _Colors extends State<SpectrumSample> {
  static const _original = HSVColor.fromAHSV(1, 208, .88, .9);
  HSVColor _color = _original;
  WinSpectrumShape _shape = .ring;

  void _change(HSVColor color) => setState(() => _color = color);

  Widget _channel(String label, double value, double max, String unit, ValueChanged<double> onChanged) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      DemoLine('$label  ${value.round()}$unit'),
      Slider<double>(value: value, max: max, step: 1, valueLabelDisplay: .off, onChanged: onChanged),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final swatch = _color.toColor();
    final ink = swatch.computeLuminance() > .18 ? const Color(0xff000000) : const Color(0xffffffff);
    return Column(
      mainAxisSize: .min,
      spacing: 14,
      crossAxisAlignment: .stretch,
      children: [
        DemoCommands([
          for (final s in WinSpectrumShape.values)
            WinToggleButton(
              key: ValueKey(s),
              value: s == _shape,
              child: s == .ring ? '色轮' : '矩形',
              onChanged: (_) => setState(() => _shape = s),
            ),
          Button(key: const ValueKey('restore-color'), child: '还原颜色', onTap: (_) => _change(_original)),
        ]),
        DemoPair(
          Center(
            child: SizedBox(
              height: 222,
              child: WinColorSpectrum(shape: _shape, value: _color, onChanged: _change),
            ),
          ),
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 10,
            children: [
              Div(
                style: .new(
                  minHeight: 52,
                  alignment: .center,
                  padding: const .all(8),
                  bgColor: swatch,
                  color: ink,
                  fontSize: 16,
                ),
                child: DemoLine(swatch.toHex().toUpperCase()),
              ),
              _channel('色相', _color.hue, 360, '°', (v) => _change(_color.withHue(v))),
              _channel('饱和度', _color.saturation * 100, 100, '%', (v) => _change(_color.withSaturation(v / 100))),
              _channel('明度', _color.value * 100, 100, '%', (v) => _change(_color.withValue(v / 100))),
            ],
          ),
        ),
        const Text('在光谱上拖动或按方向键调整颜色。按住 Shift 可一次调整 10 个单位。'),
      ],
    );
  }
}
