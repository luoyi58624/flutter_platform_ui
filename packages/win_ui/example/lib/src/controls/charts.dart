import 'dart:math' as math;

import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 不安装轮询定时器。推进一次只刷新采样视图，辅助曲线与主曲线使用相同时间点。
class const ChartSample({super.key}) extends StatefulWidget {
  @override
  State<ChartSample> createState() => _Charts();
}

class _Charts extends State<ChartSample> {
  final _phase = ValueNotifier(1);
  bool _classic = false;
  bool _secondary = true;
  bool _grid = true;

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      ValueListenableBuilder(
        valueListenable: _phase,
        builder: (_, phase, _) {
          final values = List.generate(61, (i) {
            final n = phase + i;
            return 38 + 27 * math.sin(n / 8) + 8 * math.cos(n / 2) + (n * 31 % 17);
          });
          final overlay = _secondary ? List.generate(61, (i) => 24 + math.cos((phase + i) / 4) * 13) : null;
          final now = values.last.toStringAsFixed(1);
          return Column(
            crossAxisAlignment: .stretch,
            spacing: 7,
            children: [
              DemoLine('CPU 使用率    $now%'),
              SizedBox(
                height: 188,
                child: WinHistoryChart(
                  samples: values,
                  secondary: overlay,
                  phase: phase,
                  darkGrid: _classic,
                  divisions: _grid ? 10 : 0,
                  semanticLabel: '处理器使用率示例',
                  semanticValue: '$now%',
                ),
              ),
              const DemoLine('60 秒    ·    模拟数据'),
            ],
          );
        },
      ),
      DemoCommands([
        WinRepeatButton(key: const ValueKey('advance'), onPressed: () => _phase.value++, child: '推进一秒'),
        Checkbox.toggle(label: '辅助曲线', value: _secondary, onChanged: (v) => setState(() => _secondary = v)),
        Checkbox.toggle(label: '网格线', value: _grid, onChanged: (v) => setState(() => _grid = v)),
        Checkbox.toggle(label: '资源监视器', value: _classic, onChanged: (v) => setState(() => _classic = v)),
      ]),
      const Text('长按“推进一秒”可连续采样。松开即停止，不读取真实设备状态。'),
    ],
  );
}

/// 与计算器相同的数字键帽。长按退格重复删除，确认值只留在当前窗口。
class const KeypadSample({super.key}) extends StatefulWidget {
  @override
  State<KeypadSample> createState() => _Keypad();
}

class _Keypad extends State<KeypadSample> {
  String _buffer = '';
  String _last = '—';

  void _press(String key) => setState(() {
    switch (key) {
      case '清除':
        _buffer = '';
      case '退格':
        if (_buffer.isNotEmpty) _buffer = _buffer.substring(0, _buffer.length - 1);
      case '确认':
        _last = _buffer;
        _buffer = '';
      default:
        if (_buffer.length < 8) _buffer += key;
    }
  });

  @override
  Widget build(BuildContext context) {
    final dark = ThemeModeProvider.isDark(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 11,
      children: [
        Div(
          style: .new(
            bgColor: .new(dark ? 0xff171717 : 0xffffffff),
            padding: const .symmetric(horizontal: 9, vertical: 6),
            options: WinComponents.nativeLines,
            border: .all(borderColor: .new(dark ? 0xff808080 : 0xffadadad)),
            alignment: .centerRight,
          ),
          child: FittedBox(
            fit: .scaleDown,
            child: Text(_buffer.isEmpty ? '0' : _buffer, style: const .new(fontSize: 28, fontWeight: .w600)),
          ),
        ),
        SizedBox(
          height: 212 * scale,
          child: WinUniformGrid(
            columns: 3,
            spacing: 2,
            children: [
              for (final key in ['7', '8', '9', '4', '5', '6', '1', '2', '3', '清除', '0', '退格'])
                WinKeycap(
                  key: ValueKey('pad-$key'),
                  tone: key.length == 1 ? .normal : .function,
                  repeat: key == '退格',
                  semanticLabel: key,
                  onPressed: () => _press(key),
                  child: key == '退格' ? const WinIcon(.backspace) : key,
                ),
            ],
          ),
        ),
        SizedBox(
          height: 38 * scale,
          child: WinKeycap(
            key: const ValueKey('pad-ok'),
            tone: .accent,
            child: '确认',
            onPressed: _buffer.isEmpty ? null : () => _press('确认'),
          ),
        ),
        DemoLine('上次输入：$_last'),
      ],
    );
  }
}
