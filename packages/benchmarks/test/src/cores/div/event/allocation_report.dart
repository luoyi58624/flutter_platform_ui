import 'dart:convert';
import 'dart:io';

/// 在独立 Dart 进程中复算分配，不能把解析结果的开销混入 Flutter 堆。
void main(List<String> args) {
  if (args.isEmpty || args.length > 2) throw ArgumentError('allocation_report.dart <归档.jsonl.gz> 或 <前缀> <输出.jsonl.gz>');
  final report = AllocationReport();
  final text = args.length == 1
      ? utf8.decode(gzip.decode(File(args.single).readAsBytesSync()))
      : report._merge(args.first);
  report.read(text);
  report._printTable();
  if (args.length == 2) {
    File(args.last)
      ..createSync(exclusive: true)
      ..writeAsBytesSync(gzip.encode(utf8.encode(text)));
  }
}

/// 每条轨迹在四个独立进程各采五轮，按同轮的真实投递和空驱动配对。
class AllocationReport {
  static const _rounds = 5;
  static const _modes = ['flutter', 'engine'];
  static const _groups = ['listener', 'gesture'];
  static const _short = [
    'tap',
    'tapPhases',
    'mouseTap',
    'mouseConnected',
    'secondary',
    'tap10',
    'tapExit',
    'doubleTap',
    'longPress',
  ];
  static const _gestures = [
    ..._short,
    'horizontal',
    'vertical',
    'tapDrag',
    'pan',
    'pinch',
    'rotation',
    'twoPan',
    'horizontalCancel',
    'verticalCancel',
    'panCancel',
  ];
  static const _inputs = [
    'cancel',
    'raw',
    'raw10',
    'raw100',
    'rawLeaf10',
    'rawLeaf100',
    'panZoom',
    'hover',
    'wheel',
    'wheelConsumed',
  ];
  final _rows = <String, Map>{};
  int _rejected = 0;

  String _merge(String prefix) {
    final out = StringBuffer();
    for (var round = 0; round < _rounds; round++) {
      for (final group in _groups) {
        for (final mode in _modes) {
          final file = File('$prefix$round-$mode-$group.jsonl');
          for (final line in file.readAsLinesSync()) {
            final row = jsonDecode(line) as Map;
            if (row['mode'] != mode || row['baseline'] != group) throw FormatException(file.path);
            out.writeln(jsonEncode([round, row]));
          }
        }
      }
    }
    return out.toString();
  }

  /// 拒绝缺轮、重复、负载不等、无效重采和采样中途发生 GC 的数据。
  void read(String text) {
    _rows.clear();
    _rejected = 0;
    for (final line in const LineSplitter().convert(text)) {
      final pair = jsonDecode(line);
      if (pair is! List || pair.length != 2 || pair[0] is! int || pair[1] is! Map) {
        throw const FormatException('需要 [轮号, 采样记录]');
      }
      final [int round, Map row] = pair;
      final group = row['baseline'], mode = row['mode'], scene = row['scene'];
      final key = '$round.$mode.$group.$scene';
      final n = switch (scene) {
        'raw100' || 'rawLeaf100' => 1,
        'tap10' => 12,
        _ => _short.contains(scene) || scene == 'cancel' ? 48 : 3,
      };
      final rejected = row['rejected'];
      if (round < 0 ||
          round >= _rounds ||
          _rows.containsKey(key) ||
          !_modes.contains(mode) ||
          !_groups.contains(group) ||
          !_gestures.contains(scene) && !_inputs.contains(scene) ||
          row['count'] != n ||
          rejected is! List ||
          rejected.length > 2 ||
          row['retries'] != rejected.length) {
        throw FormatException('轨迹或批次错误: $key');
      }
      for (final gc in rejected) {
        if (gc is! List || gc.length != 6 || gc.any((v) => v is! int || v < 0)) {
          throw FormatException('无效重采: $key');
        }
        if (gc case [> 0, 0, > 0, > 0, 0, > 0]) throw FormatException('不应丢弃有效配对: $key');
      }
      for (final sample in [row['control'], row['active']]) {
        if (sample is! Map ||
            sample['gc'] != 0 ||
            sample['beforeGC'] is! int ||
            sample['beforeGC'] < 1 ||
            sample['afterGC'] is! int ||
            sample['afterGC'] < 1 ||
            sample['classes'] is! Map ||
            (sample['classes'] as Map).isEmpty ||
            !_delta(sample['total']) ||
            !(sample['classes'] as Map).values.every(_delta)) {
          throw FormatException('无效采样: $key');
        }
      }
      // 用业务实际收到的回调与位移核对工作量，不能要求某一版 SDK 必须创建特定数量的包装对象。
      if (n == 1) {
        final layers = scene == 'raw100' ? 100 : 1;
        final calls = row['active']['calls'];
        if (calls is! List ||
            calls.length != 5 ||
            calls[0] != layers ||
            calls[1] != 64 * layers ||
            calls[2] != layers ||
            calls[3] != 128 * layers ||
            calls[4] != 0) {
          throw FormatException('深层回调工作量异常: $key');
        }
      }
      _rejected += rejected.length;
      _rows[key] = row;
    }
    if (_rows.length != _rounds * _modes.length * _groups.length * (_gestures.length + _inputs.length)) {
      throw const FormatException('配对样本不完整');
    }
  }

  static bool _delta(Object? v) => v is List && v.length == 4 && v.every((e) => e is int);

  /// 先逐轮扣除空驱动，不截断负差。类缺省表示实例数未变化，不能用类表相加替代 total。
  List<double> _values(String id, {String? type, int column = 1}) {
    final values = <double>[];
    for (var round = 0; round < _rounds; round++) {
      final row = _rows['$round.$id']!;
      int value(Map sample) => type == null ? sample['total'][column] : sample['classes'][type]?[column] ?? 0;
      values.add((value(row['active']) - value(row['control'])) / row['count']);
    }
    return values..sort();
  }

  void _printTable() {
    stdout.writeln('${_rows.length} 组，因 GC 重采 $_rejected 次');
    stdout.writeln('| 轨迹 | Listener | 引擎原始 | 原始比 | Flutter | 引擎 | 配置比 |');
    stdout.writeln('|---|---:|---:|---:|---:|---:|---:|');
    for (final scene in [..._gestures, ..._inputs]) {
      String pair(String group) {
        final a = _values('flutter.$group.$scene')[_rounds ~/ 2];
        final b = _values('engine.$group.$scene')[_rounds ~/ 2];
        return '${a.round()} | ${b.round()} | ${a > 0 ? (b / a).toStringAsFixed(3) : "—"}';
      }

      stdout.writeln('| $scene | ${pair('listener')} | ${pair('gesture')} |');
    }
    stdout.writeln('\n| 原始轨迹 | 侧 | 每条字节范围 | 详情或 Move 包装类 | 个数 | 字节 |');
    stdout.writeln('|---|---|---:|---|---:|---:|');
    for (final scene in ['raw', 'raw10', 'raw100', 'rawLeaf100']) {
      for (final mode in _modes) {
        final id = '$mode.listener.$scene';
        final bytes = _values(id);
        final type = mode == 'engine' ? 'PointerEventDetails' : '_TransformedPointerMoveEvent';
        int get(int i) => _values(id, type: type, column: i)[_rounds ~/ 2].round();
        stdout.writeln(
          '| $scene | $mode | ${bytes.first.round()}–${bytes.last.round()} | `$type` | ${get(0)} | ${get(1)} |',
        );
      }
    }
  }
}
