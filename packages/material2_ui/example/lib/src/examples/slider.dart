import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 播客片段设置。端点始终表示原始录音的时间，倍速只影响播放时长。
class SliderExample extends StatefulWidget {
  const SliderExample({super.key});

  @override
  State<SliderExample> createState() => _SliderExampleState();
}

class _SliderExampleState extends State<SliderExample> {
  static const _length = 240.0;
  static const _initialClip = [30.0, 150.0];
  static const _initialRate = 1.25;
  static const _initialVolume = 70.0;
  final _clip = ValueNotifier(_initialClip);
  final _rate = ValueNotifier(_initialRate);
  final _volume = ValueNotifier(_initialVolume);
  late final _timing = Listenable.merge([_clip, _rate]);

  @override
  void dispose() {
    _clip.dispose();
    _rate.dispose();
    _volume.dispose();
    super.dispose();
  }

  void _reset() {
    _clip.value = _initialClip;
    _rate.value = _initialRate;
    _volume.value = _initialVolume;
  }

  static String _time(double seconds) {
    final total = seconds.round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  static String _speed(double rate) => rate == rate.round() ? rate.toStringAsFixed(0) : rate.toString();

  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    return MyCard(
      title: '播客片段',
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              Div(
                style: Style(iconSize: 24, iconColor: theme.primary),
                child: Icons.graphic_eq,
              ),
              const Expanded(
                child: Div(
                  style: Style(fontWeight: .w600),
                  child: '清晨的街道',
                ),
              ),
              Text(
                _time(_length),
                textDirection: .ltr,
                style: TextStyle(color: theme.textColor.withValues(alpha: .68)),
              ),
            ],
          ),
          const M2Divider(),
          _setting(
            '截取区间',
            _clip,
            (v) => '${_time(v.first)} – ${_time(v.last)}',
            M2Slider<List<double>>.range(
              key: const Key('clip'),
              modelValue: _clip,
              max: _length,
              step: 1,
              disableSwap: true,
              valueLabelFormat: (v, index) => '${index == 0 ? '开始' : '结束'} ${_time(v)}',
            ),
          ),
          _setting(
            '播放速度',
            _rate,
            (v) => '${_speed(v)}×',
            M2Slider<double>(
              key: const Key('rate'),
              modelValue: _rate,
              min: .5,
              max: 2,
              step: .25,
              marks: true,
              valueLabelFormat: (v, _) => '速度 ${_speed(v)} 倍',
            ),
          ),
          _setting(
            '音量',
            _volume,
            (v) => '${v.round()}%',
            M2Slider<double>(
              key: const Key('volume'),
              modelValue: _volume,
              valueLabelFormat: (v, _) => '音量 ${v.round()}%',
            ),
          ),
          const M2Divider(),
          Wrap(
            alignment: .spaceBetween,
            crossAxisAlignment: .center,
            spacing: 12,
            children: [
              ListenableBuilder(
                listenable: _timing,
                builder: (_, _) {
                  final duration = (_clip.value.last - _clip.value.first) / _rate.value;
                  return Text(
                    duration == 0 ? '尚未选择片段' : '播放时长 ${_time(duration)}',
                    style: TextStyle(fontWeight: .w600, color: theme.primary),
                  );
                },
              ),
              M2Button(
                key: const Key('reset-clip'),
                type: .primary,
                variant: .text,
                onTap: (_) => _reset(),
                child: '重置',
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 只有读数订阅模型；滑块直接双向绑定，拖动不替换其它滑块与同级操作。
  /// 读屏通过 valueLabelFormat 获取带名称的数值，不重复朗读视觉标题。
  Widget _setting<T>(String name, ValueNotifier<T> model, String Function(T) format, M2Slider<T> slider) => Column(
    crossAxisAlignment: .stretch,
    children: [
      ExcludeSemantics(
        child: Wrap(
          alignment: .spaceBetween,
          crossAxisAlignment: .center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Div(child: name),
            ValueListenableBuilder<T>(
              valueListenable: model,
              builder: (context, value, _) => Text(
                format(value),
                textDirection: .ltr,
                style: TextStyle(fontSize: 14, fontWeight: .w600, color: Div.of(context).primary),
              ),
            ),
          ],
        ),
      ),
      slider,
    ],
  );
}
