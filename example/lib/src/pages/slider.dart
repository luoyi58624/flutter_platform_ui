import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 同一个外观用于单值、刻度和双端点区间，核心组件只处理交互与定位。
class SliderPage extends StatefulWidget {
  const SliderPage({super.key});

  @override
  State<SliderPage> createState() => _SliderPageState();
}

class _SliderPageState extends State<SliderPage> {
  final _position = ValueNotifier(35.0);
  final _speed = ValueNotifier(1.0);
  final _volume = ValueNotifier(60.0);
  List<double> _clip = const [20, 80];

  @override
  void dispose() {
    _position.dispose();
    _speed.dispose();
    _volume.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '滑块',
    child: Scroll(
      children: [
        Div(
          style: .new(
            padding: const .all(24),
            vars: {Tokens.slider: SliderThemeData(trackHeight: 6, builder: _appearance)},
          ),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              ValueListenableBuilder(
                valueListenable: _position,
                builder: (_, value, _) => Text('播放进度 · ${value.round()}%'),
              ),
              Slider<double>(modelValue: _position, buffer: 70, valueLabelFormat: (v, _) => '${v.round()}%'),
              const Divider(),
              const Text('播放速度 · 仅选择刻度'),
              Slider<double>(
                modelValue: _speed,
                min: .5,
                max: 2,
                marks: const [
                  SliderMark(value: .5, label: '0.5×'),
                  SliderMark(value: 1, label: '1×'),
                  SliderMark(value: 1.5, label: '1.5×'),
                  SliderMark(value: 2, label: '2×'),
                ],
                valueLabelDisplay: .off,
              ),
              const Divider(),
              Text('截取片段 · ${_clip.first.round()}–${_clip.last.round()} 秒'),
              Slider<List<double>>.range(
                value: _clip,
                step: 5,
                marks: true,
                commitOnEnd: true,
                onChanged: (next) => setState(() => _clip = next),
                valueLabelFormat: (v, _) => '${v.round()}s',
              ),
              const Text('拖动时预览，松开后更新区间。', style: .new(fontSize: 13, color: .new(0xff64748b))),
              const Divider(),
              const Text('音量 · 相对拖动'),
              Slider<double>(modelValue: _volume, relativeDrag: true, step: 1),
              Slider<double>(value: 60, disabled: true),
            ],
          ),
        ),
      ],
    ),
  );

  SliderStyle _appearance(BuildContext context, SliderState state) {
    const accent = Color(0xff2861dd);
    Div bar(Color color) => .new(
      style: .new(bgColor: color, borderRadius: .circular(3)),
    );
    return .new(
      style: const .new(
        cursor: SystemMouseCursors.click,
        onDisabled: .new(opacity: .4, cursor: SystemMouseCursors.forbidden),
      ),
      rail: bar(const Color(0xffe5ebf6)),
      buffer: bar(const Color(0xffabc4f8)),
      fill: bar(accent),
      markBuilder: (_, _, selected) => Div(
        style: .new(
          width: 3,
          height: 3,
          borderRadius: .circular(2),
          bgColor: selected ? const Color(0xffffffff) : accent,
        ),
      ),
      thumbBuilder: (_, index) => Div(
        style: .new(
          bgColor: const Color(0xffffffff),
          borderRadius: .circular(10),
          border: Border.all(borderWidth: state.isThumbPressed(index) ? 5 : 3, borderColor: accent),
          outline: state.isThumbFocused(index) || state.isThumbHovered(index)
              ? const Outline(outlineColor: Color(0x552861dd), outlineWidth: 4)
              : null,
        ),
      ),
      valueLabelBuilder: (_, _, label) => Div(
        style: const .new(
          transform: Transform.translateY(-26),
          bgColor: accent,
          color: Color(0xffffffff),
          fontSize: 12,
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
        child: label,
      ),
    );
  }
}
