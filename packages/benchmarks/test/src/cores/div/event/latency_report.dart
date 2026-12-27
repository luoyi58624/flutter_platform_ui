import 'dart:convert';
import 'dart:io';

/// 独立帧探针：复算五轮归档，或由二十份独立进程的原始输出创建归档。
void main(List<String> args) {
  if (args.isEmpty || args.length > 2) throw ArgumentError('latency_report.dart <前缀|csv.gz> [输出.csv.gz]');
  final report = FrameReport();
  final input = args.first;
  final data = input.endsWith('.gz') ? utf8.decode(gzip.decode(File(input).readAsBytesSync())) : report.merge(input);
  report.read(data);
  report.printTable();
  if (args.length == 2) {
    File(args.last)
      ..createSync(exclusive: true)
      ..writeAsBytesSync(gzip.encode(utf8.encode(data)));
  }
}

/// send 至回调和绘制使用进程内单调时钟，UI/raster 使用引擎帧计时，各自作差。
typedef _Row = ({
  int round,
  double first,
  double last,
  double sync,
  double paint,
  double before,
  int build,
  int raster,
  int span,
  double? gap,
});

/// 用实际回调数、触发阶段和帧号核对 Listener 与完整手势，不混入吞吐批次。
class FrameReport {
  static const _rounds = 5;
  static const _header =
      'mode,baseline,scene,batch,step,phase,count,frequency,send,first,last,returned,paint,frame,vsync,build,raster,totalSpan,hz,dpr,origin';
  static const _clicks = [
    'tap',
    'tapPhases',
    'mouseTap',
    'mouseConnected',
    'secondary',
    'tap10',
    'tapExit',
    'doubleTap',
  ];
  static const _short = [..._clicks, 'longPress', 'cancel'];
  static const _updates = [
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
  static const _scenes = [
    ..._short,
    ..._updates,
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
  static const _modes = ['flutter', 'engine'];
  static const _baselines = ['listener', 'gesture'];
  final _groups = <String, Map<String, List<_Row>>>{};
  (int, double, double)? _display;

  /// 合并前核对每个文件的进程身份，不能把两侧对调后仍然通过验收。
  String merge(String prefix) {
    final csv = StringBuffer('round,$_header\n');
    for (var round = 0; round < _rounds; round++) {
      for (final mode in _modes) {
        for (final base in _baselines) {
          final file = File('$prefix$round-$mode-$base.csv');
          final rows = file.readAsLinesSync();
          if (rows.isEmpty || rows.first != _header) throw FormatException(file.path);
          for (final row in rows.skip(1)) {
            if (!row.startsWith('$mode,$base,')) throw FormatException(row);
            csv.writeln('$round,$row');
          }
        }
      }
    }
    return csv.toString();
  }

  /// 验证场景、每批笔号与每笔业务量，并要求每条记录对应独立且递增的绘制帧。
  void read(String csv) {
    _groups.clear();
    _display = null;
    final lines = const LineSplitter().convert(csv);
    if (lines.isEmpty || lines.first != 'round,$_header') throw const FormatException('表头错误');
    final counts = <String, int>{};
    final previous = <String, ({int frame, int vsync, int paint, String scene})>{};
    for (final line in lines.skip(1)) {
      final f = line.split(',');
      if (f.length != 22) throw FormatException(line);
      final round = int.parse(f[0]), mode = f[1], base = f[2], scene = f[3];
      final group = '$base.$mode', process = '$round.$group', id = '$process.$scene';
      final index = counts[id] ?? 0;
      final short = _short.contains(scene);
      final step = short ? 0 : index % 64;
      final timeout = scene == 'longPress' && base == 'gesture';
      final phase = switch (scene) {
        'longPress' when timeout => 'timeout',
        'tapExit' => 'exit',
        'cancel' => 'cancel',
        _ => short ? 'up' : 'update',
      };
      final callbacks = switch (scene) {
        'raw100' => 100,
        'raw10' => 10,
        'tap10' when base == 'listener' => 10,
        _ => 1,
      };
      if (round < 0 ||
          round >= _rounds ||
          f[0] != '$round' ||
          !_modes.contains(mode) ||
          !_baselines.contains(base) ||
          !_scenes.contains(scene) ||
          int.parse(f[4]) != (short ? index : index ~/ 64) ||
          int.parse(f[5]) != step ||
          f[6] != phase ||
          int.parse(f[7]) != callbacks) {
        throw FormatException(line);
      }
      final hz = double.parse(f[19]), dpr = double.parse(f[20]);
      final frequency = int.parse(f[8]);
      _display ??= (frequency, hz, dpr);
      if (frequency <= 0 || hz <= 0 || !hz.isFinite || dpr <= 0 || !dpr.isFinite || _display != (frequency, hz, dpr)) {
        throw FormatException('显示参数或时钟变化：$line');
      }
      final send = int.parse(f[9]), first = int.parse(f[10]), last = int.parse(f[11]);
      final returned = int.parse(f[12]), paint = int.parse(f[13]), origin = int.parse(f[21]);
      final frame = int.parse(f[14]), vsync = int.parse(f[15]);
      final build = int.parse(f[16]), raster = int.parse(f[17]), span = int.parse(f[18]);
      final prior = previous[process];
      if (origin < 0 ||
          origin > send ||
          (short && !timeout ? origin == send : origin != send) ||
          first < send ||
          last < first ||
          callbacks == 1 && first != last ||
          returned < send ||
          paint < returned ||
          paint < last ||
          (timeout ? first <= returned : last > returned) ||
          frame < 0 ||
          build < 0 ||
          raster < 0 ||
          span < build + raster ||
          step > 0 && prior?.scene != scene ||
          prior != null && (frame <= prior.frame || vsync <= prior.vsync || origin < prior.paint)) {
        throw FormatException('时序异常：$line');
      }
      final factor = 1e6 / frequency;
      ((_groups[group] ??= {})[scene] ??= []).add((
        round: round,
        first: (first - send) * factor,
        last: (last - send) * factor,
        sync: (returned - send) * factor,
        paint: (paint - send) * factor,
        before: (send - origin) * factor,
        build: build,
        raster: raster,
        span: span,
        gap: step == 0 ? null : (vsync - prior!.vsync) * hz / 1e6,
      ));
      previous[process] = (frame: frame, vsync: vsync, paint: paint, scene: scene);
      counts[id] = index + 1;
    }
    if (counts.length != _rounds * _modes.length * _baselines.length * _scenes.length ||
        counts.entries.any((e) => e.value != (_short.contains(e.key.split('.').last) ? 16 : 128))) {
      throw const FormatException('需要五轮四组、每组 29 个完整场景');
    }
  }

  static double _median(List<num> v) => (v[(v.length - 1) ~/ 2] + v[v.length ~/ 2]) / 2;

  static String _stats(Iterable<num> values) {
    final v = values.toList()..sort();
    final n = v.length;
    return [_median(v), v[(n * .95).ceil() - 1], v[(n * .99).ceil() - 1]].map((x) => x.toStringAsFixed(1)).join(' / ');
  }

  /// 分别列出逐笔分位数和各进程的中位数，避免混合样本掩盖轮次间的波动。
  void printTable() {
    final (frequency, hz, dpr) = _display!;
    final budget = 1e6 / hz;
    stdout.writeln('$hz Hz，DPR $dpr，计时频率 $frequency Hz，单帧预算 ${budget.toStringAsFixed(1)} µs。\n');
    stdout.writeln('| 输入到首回调 | Listener | 引擎原始 | 官方手势配置 | 引擎手势配置 |');
    stdout.writeln('|---|---:|---:|---:|---:|');
    for (final scene in _scenes) {
      final cells = [
        for (final base in _baselines)
          for (final mode in _modes)
            _stats(
              _groups['$base.$mode']![scene]!.map(
                (s) => s.first - (scene == 'longPress' && base == 'gesture' ? 500000 : 0),
              ),
            ),
      ];
      stdout.writeln('| $scene | ${cells.join(' | ')} |');
    }
    stdout.writeln('\n| 组别 | 帧数 | UI | 栅格 | 总跨度 | UI / 栅格 / 总跨度超预算 | 长间隔 / 连续间隔 |');
    stdout.writeln('|---|---:|---:|---:|---:|---:|---:|');
    for (final group in _groups.entries) {
      final frames = group.value.values.expand((v) => v).toList();
      final metrics = [frames.map((s) => s.build), frames.map((s) => s.raster), frames.map((s) => s.span)];
      final over = metrics.map((m) => m.where((v) => v > budget).length).join(' / ');
      final gaps = frames.map((s) => s.gap).nonNulls;
      stdout.writeln(
        '| ${group.key} | ${frames.length} | ${metrics.map(_stats).join(' | ')} | $over | ${gaps.where((g) => g > 1.5).length} / ${gaps.length} |',
      );
    }
    stdout.writeln('\n| 手势首回调 | Flutter 各轮 p50 | 引擎各轮 p50 | 引擎较早轮数 |');
    stdout.writeln('|---|---:|---:|---:|');
    for (final scene in [..._clicks, ..._updates]) {
      List<double> medians(String mode) {
        final rows = _groups['gesture.$mode']![scene]!;
        return List.generate(_rounds, (i) {
          final values = rows.where((r) => r.round == i).map((r) => r.first).toList()..sort();
          return _median(values);
        });
      }

      final a = medians('flutter'), b = medians('engine');
      // 中位数精度为半个 tick；浮点舍入不能把同一刻算作更早到达。
      final wins = b.indexed.where((v) => ((a[v.$1] - v.$2) * frequency / 500000).round() > 0).length;
      String cell(List<double> values) => values.map((v) => v.toStringAsFixed(2)).join(' / ');
      stdout.writeln('| $scene | ${cell(a)} | ${cell(b)} | $wins/$_rounds |');
    }
    stdout.writeln('\n| 组别 / 轨迹 | 首笔 Down 到触发输入 | 到末回调 | 同步返回 | 到画笔入口 |');
    stdout.writeln('|---|---:|---:|---:|---:|');
    for (final group in _groups.entries) {
      for (final scene in _scenes) {
        final rows = group.value[scene]!;
        final before = _short.contains(scene) && rows.first.before > 0 ? _stats(rows.map((s) => s.before)) : '—';
        stdout.writeln(
          '| ${group.key}.$scene | $before | ${_stats(rows.map((s) => s.last))} | ${_stats(rows.map((s) => s.sync))} | ${_stats(rows.map((s) => s.paint))} |',
        );
      }
    }
  }
}
