import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

typedef _Row = Map<String, dynamic>;

/// 离线汇总。传入 record.ps1 的输出目录可另存 gzip；只传 gzip 可重算同一份表。
void main(List<String> arguments) {
  final split = arguments.contains('--direction');
  final whole = arguments.contains('--whole');
  if (whole && split) throw ArgumentError('整趟统计与拆分方向不能同时使用');
  final args = arguments.where((a) => a != '--direction' && a != '--whole').toList();
  if (args.isEmpty || args.length > 2) {
    throw ArgumentError('report.dart <directory|archive.gz> [archive.gz] [--direction|--whole]');
  }
  final files = Directory(args.first);
  final lines = files.existsSync()
      ? (files
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .map((f) => f.readAsStringSync())
            .toList()
          ..sort())
      : const LineSplitter().convert(utf8.decode(gzip.decode(File(args.first).readAsBytesSync())));
  var forward = false;
  var suite = 1;
  final runs = <(String, int, int), List<_Row>>{};
  var gaps = 0;
  String? environment;
  for (final line in lines) {
    final run = jsonDecode(line) as _Row;
    suite = run['suite'] as int? ?? 1;
    if (suite != 1 && suite != 2) throw FormatException('未知基准版本 $suite');
    final trace = run['trace'] ?? 'roundtrip';
    if (!const {'forward', 'roundtrip'}.contains(trace)) throw FormatException('未知滑动轨迹 $trace');
    forward = trace == 'forward';
    final scene = run['scene'] as String;
    final round = run['round'] as int;
    final n = run['n'] as int;
    final key = (scene, n, round);
    final env = jsonEncode({
      'trace': trace,
      for (final k in ['suite', 'commit', 'sdk', 'device', 'os', 'mode', 'hz', 'dpr', 'semantics', 'unit']) k: run[k],
    });
    environment ??= env;
    if (env != environment || run['mode'] != 'profile' || run['unit'] != 'us' || runs.containsKey(key)) {
      throw FormatException('混入不同环境或重复进程 $key');
    }
    final frames = (run['frames'] as List).cast<_Row>();
    if (frames.length != 128 || run['order'] != (round.isEven ? 'normal' : 'reverse')) {
      throw FormatException('帧数或顺序不符 $key');
    }
    var pixels = 576;
    for (var j = 0; j < frames.length; j++) {
      final frame = frames[j];
      final dy = forward
          ? -48
          : j < 64
          ? (j < 32 ? -12 : 12)
          : (j % 16 < 8 ? -48 : 48);
      pixels -= dy;
      final step = j == 0 ? 1 : (frame['id'] as int) - (frames[j - 1]['id'] as int);
      if (step < 1 ||
          frame['dy'] != dy ||
          (frame['pixels'] - pixels).abs() > .01 ||
          frame['offset'] < 0 ||
          frame['offset'] > frame['ui'] ||
          frame['live'] <= 0) {
        throw FormatException('轨迹或帧号不符 $key #$j');
      }
      // 每个 move 都有对应的 FrameTiming；两次 move 之间可能有非采样帧。
      gaps += step - 1;
    }
    runs[key] = frames;
  }

  final sizes = forward ? [100000] : [1000, 100000, 1000000];
  final scenes = [
    'flutterList',
    'coreList',
    'flutterGrid',
    'coreGrid',
    'flutterText',
    'coreText',
    if (suite == 2) ...['flutterFixed', 'coreFixed', 'flutterBox', 'coreBox'],
    'naturalGrid',
    'masonry',
    'recycler',
    'typed',
  ];
  final required = {
    for (final scene in scenes)
      for (final n in sizes)
        for (var round = 0; round < 6; round++) (scene, n, round),
  };
  if (runs.length != required.length || !required.every(runs.containsKey)) {
    throw FormatException(
      '须提供 ${scenes.length} 场景 × ${sizes.length} 规模 × 6 轮，实际 ${runs.length}，缺 ${required.difference(runs.keys.toSet()).take(3)}',
    );
  }
  if (args.length == 2) {
    final target = File(args.last)..createSync(exclusive: true);
    target.writeAsBytesSync(gzip.encode(utf8.encode('${lines.join('\n')}\n')));
  }
  stderr.writeln('$environment 进程=${runs.length} 滑动帧=${128 * runs.length} 额外帧号=$gaps');
  stdout.writeln(
    'scene,n,dy,frames,ui50,ui95,ui95min,ui95max,worst,raster50,raster95,dispatch50,dispatch95,'
    'layout50,layout95,paint50,paint95,builds,layouts,mounts,liveMax,types,slots,uiMean,layoutMean,rasterMean',
  );
  for (final scene in scenes) {
    for (final n in sizes) {
      for (final speed
          in whole
              ? [0]
              : forward
              ? [split ? -48 : 48]
              : split
              ? [-12, 12, -48, 48]
              : [12, 48]) {
        final batches = [
          for (var i = 0; i < 6; i++)
            runs[(scene, n, i)]!.where((f) => whole || (split ? f['dy'] : f['dy'].abs()) == speed).toList(),
        ];
        // 不拼接六轮后再取尾分位：每轮先独立做 nearest-rank，再对六个结果取中位数。
        List<int> rounds(int Function(List<_Row>) metric) => batches.map(metric).toList()..sort();
        num median(List<int> values) => (values[2] + values[3]) / 2;
        List<int> quantile(String metric, int percent) => rounds((rows) {
          final values = [for (final row in rows) row[metric] as int]..sort();
          return values[(values.length * percent / 100).ceil() - 1];
        });
        num total(String metric) => median(rounds((rows) => rows.fold<int>(0, (a, row) => a + (row[metric] as int))));
        final p95 = quantile('ui', 95);
        stdout.writeln(
          [
            scene,
            n,
            whole ? 'all' : speed,
            batches.first.length * 6,
            median(quantile('ui', 50)),
            median(p95),
            p95.first,
            p95.last,
            quantile('ui', 100).last,
            for (final m in ['raster', 'dispatch', 'layout', 'paint']) ...[
              median(quantile(m, 50)),
              median(quantile(m, 95)),
            ],
            total('builds'),
            total('layouts'),
            total('mounts'),
            batches.expand((b) => b).map((f) => f['live'] as int).reduce(max),
            total('types'),
            total('slots'),
            // 含跳过布局的帧，六轮各自按实际帧数求均值后再取中位数。
            for (final key in ['ui', 'layout', 'raster']) (total(key) / batches.first.length).toStringAsFixed(2),
          ].join(','),
        );
      }
    }
  }
}
