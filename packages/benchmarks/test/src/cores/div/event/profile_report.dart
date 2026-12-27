import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// 按轮配对重采样，不能把同一进程的连续批次当作独立实验。
/// 输入为同一前缀的 CSV 组，或归档的单个 csv.gz。历史与当前规格分别严格校验。
void main(List<String> args) {
  // Windows 和 Chrome 正式采样统一为 20 × 200；--web 仅复算之前的 10 × 100 短测。
  final shortRun = args.firstOrNull == '--web';
  final legacy = shortRun || args.firstOrNull == '--legacy';
  final extended = !legacy && args.firstOrNull != '--v25';
  if (!extended) args = args.sublist(1);
  if (args.isEmpty || args.length > 2) {
    throw ArgumentError('profile_report.dart [--web|--legacy|--v25] <前缀|csv.gz> [输出.csv.gz]');
  }
  final data = _Report(shortRun ? 10 : 20, shortRun ? 100 : 200, legacy, extended);
  final input = args.first;
  final rows = input.endsWith('.gz') ? utf8.decode(gzip.decode(File(input).readAsBytesSync())) : data.merge(input);
  data.read(rows);
  data.printTable();
  if (args.length == 2) {
    File(args.last)
      ..createSync(exclusive: true)
      ..writeAsBytesSync(gzip.encode(utf8.encode(rows)));
  }
}

class _Report {
  _Report(this._rounds, this._batches, this._legacy, this._extended);
  final bool _legacy, _extended;
  final int _rounds, _batches;
  static const _header = 'mode,baseline,scene,batch,repeats,full,sync,start,update,end,settled';
  static const _sides = ['flutter', 'engine'];
  static const _types = ['listener', 'gesture'];
  late final _clicks = [
    'tap',
    'tapPhases',
    'mouseTap',
    if (!_legacy) 'mouseConnected',
    'secondary',
    if (_extended) 'tap10',
  ];
  late final _taps = [..._clicks, if (_extended) 'tapExit', 'doubleTap', 'longPress'];
  static const _drags = ['horizontal', 'vertical', 'tapDrag', 'pan'];
  late final _updates = [
    ..._drags,
    'pinch',
    'rotation',
    if (_extended) 'twoPan',
    'horizontalCancel',
    'verticalCancel',
    'panCancel',
  ];
  static const _inputs = ['cancel', 'raw', 'raw10', 'raw100', 'rawLeaf10', 'rawLeaf100', 'panZoom', 'hover', 'wheel'];
  late final _scenes = [..._taps, ..._updates, ..._inputs, if (_extended) 'wheelConsumed'];
  final values = <String, List<(double, int)>>{};

  String merge(String prefix) {
    final result = StringBuffer('round,$_header\n');
    for (var i = 0; i < _rounds; i++) {
      for (final baseline in _types) {
        for (final side in _sides) {
          final file = File('$prefix$i-$side-$baseline.csv');
          final rows = file.readAsLinesSync();
          if (rows.first != _header || rows.length != 1 + _batches * _scenes.length) throw FormatException(file.path);
          for (final row in rows.skip(1)) {
            if (!row.startsWith('$side,$baseline,')) throw FormatException(row);
            result.writeln('$i,$row');
          }
        }
      }
    }
    return result.toString();
  }

  /// 批号必须连续，拒绝漏批、重复批和把不同工作量的均值放进同一次统计。
  void read(String csv) {
    final rows = const LineSplitter().convert(csv);
    if (rows.first != 'round,$_header') throw const FormatException('表头错误');
    final counts = <String, int>{};
    for (final row in rows.skip(1)) {
      final f = row.split(',');
      if (f.length != 12) throw FormatException(row);
      final round = int.parse(f[0]);
      final side = f[1], type = f[2], scene = f[3];
      final short = _taps.contains(scene) || scene == 'cancel';
      final id = '$round.$side.$type.$scene';
      if (!_sides.contains(side) ||
          !_types.contains(type) ||
          !_scenes.contains(scene) ||
          round < 0 ||
          round >= _rounds ||
          int.parse(f[4]) != (counts[id] ?? 0) ||
          f[5] != (short ? '32' : '4')) {
        throw FormatException(row);
      }
      counts[id] = (counts[id] ?? 0) + 1;
      void add(String metric, int index) {
        final v = double.parse(f[index]);
        // Web 的分段计时可能被量化为零，整批主指标仍必须为正。
        if (!v.isFinite || v < 0 || v == 0 && metric != 'start' && metric != 'end') throw FormatException(row);
        (values['$type.$scene.$metric.$side'] ??= []).add((v, round));
      }

      if (_clicks.contains(scene)) {
        add('start', 8);
        add('end', 10);
        add('settled', 11);
      }
      if (type == 'listener') {
        if (short) {
          add('sync', 7);
        } else {
          add('update', 9);
        }
      } else {
        if (_taps.contains(scene) && scene != 'longPress') add('sync', 7);
        if (_taps.contains(scene) || _drags.contains(scene)) add('full', 6);
        if (_updates.contains(scene)) add('update', 9);
      }
    }
    if (counts.length != _rounds * 4 * _scenes.length || counts.values.any((n) => n != _batches)) {
      throw FormatException('需要每侧 $_rounds 轮 × $_batches 批完整数据');
    }
  }

  /// 每侧只排序一次。第 i 轮被抽到几次，该轮的每批就占几个秩位。
  static List<double> _stats(List<(double, int)> data, List<int> weights) {
    var index = 0, total = 0;
    double at(int rank) {
      while (total < rank) {
        total += weights[data[index++].$2];
      }
      return data[index - 1].$1;
    }

    final n = data.length;
    return [(at(n ~/ 2) + at(n ~/ 2 + 1)) / 2, at((n * .95).ceil()), at((n * .99).ceil())];
  }

  void printTable() {
    // 固定种子，每次都抽同一组进程对；不对进程内的批次单独重采样。
    final random = Random(20261226);
    final all = List.filled(_rounds, 1);
    final draws = List.generate(5000, (_) {
      final weights = List.filled(_rounds, 0);
      for (var i = 0; i < _rounds; i++) {
        weights[random.nextInt(_rounds)]++;
      }
      return weights;
    });
    for (final series in values.values) {
      series.sort((x, y) => x.$1.compareTo(y.$1));
    }

    // 固定 Listener 为参照：只横看同轨迹、同一计时段。长按依赖计时器，不用 sync 比。
    stdout.writeln('| 轨迹 | Listener | 引擎原始 | GestureDetector | 引擎手势 | 引擎手势 / Listener |');
    stdout.writeln('|---|---:|---:|---:|---:|---:|');
    for (final scene in [..._taps, ..._drags, 'pinch', 'rotation', if (_extended) 'twoPan']) {
      if (scene == 'longPress') continue;
      final key = '$scene.${_taps.contains(scene) ? "sync" : "update"}';
      final times = [
        for (final type in _types)
          for (final side in _sides) _stats(values['$type.$key.$side']!, all).first,
      ];
      final cells = times.map((v) => v.toStringAsFixed(3)).join(' | ');
      stdout.writeln('| $key | $cells | ${(times.last / times.first).toStringAsFixed(2)}× |');
    }
    stdout.writeln();
    for (final type in _types) {
      stdout.writeln('| $type | 官方 p50/95/99 | 引擎 p50/95/99 | 比值 p50/95/99 | 95% CI 上界 p50/95 | 结论 |');
      stdout.writeln('|---|---:|---:|---:|---:|---|');
      for (final scene in _scenes) {
        for (final metric in ['sync', 'full', 'update']) {
          if (type == 'gesture' && metric == 'sync') continue;
          final k = '$type.$scene.$metric';
          final a = values['$k.flutter'];
          if (a == null) continue;
          final b = values['$k.engine']!;
          final p = _stats(a, all), q = _stats(b, all);
          final ratios = [<double>[], <double>[]];
          for (final weights in draws) {
            final x = _stats(a, weights), y = _stats(b, weights);
            ratios[0].add(y[0] / x[0]);
            ratios[1].add(y[1] / x[1]);
          }
          double upper(int j) => (ratios[j]..sort())[(.975 * draws.length).ceil() - 1];
          final ratio = [for (var i = 0; i < 3; i++) q[i] / p[i]];
          final ci = [upper(0), upper(1)];
          final ok = ratio[0] <= .90 && ratio[1] <= .95 && ratio[2] <= 1 && ci.every((v) => v < 1);
          final result = type == 'listener' ? '诊断' : (ok ? '通过' : '未通过');
          String show(List<double> v) => v.map((x) => x.toStringAsFixed(3)).join(' / ');
          stdout.writeln('| $scene.$metric | ${show(p)} | ${show(q)} | ${show(ratio)} | ${show(ci)} | $result |');
        }
      }
      stdout.writeln();
    }
    // 单击分段只诊断成本来源，不改变上方主指标或通过条件。
    stdout.writeln('| 点击阶段 p50/95 | Listener | 引擎原始 | GestureDetector | 引擎手势 |');
    stdout.writeln('|---|---:|---:|---:|---:|');
    for (final scene in _clicks) {
      for (final stage in ['start', 'end', 'settled']) {
        final cells = [
          for (final type in _types)
            for (final side in _sides)
              _stats(values['$type.$scene.$stage.$side']!, all).take(2).map((v) => v.toStringAsFixed(3)).join(' / '),
        ];
        stdout.writeln('| $scene.$stage | ${cells.join(' | ')} |');
      }
    }
  }
}
