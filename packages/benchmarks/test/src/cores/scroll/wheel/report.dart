import 'dart:convert';
import 'dart:io';

typedef _Row = Map<String, dynamic>;

/// 两个采样目录按传入顺序比较并归档，也可仅从归档重算。无需启动 Flutter。
void main(List<String> args) {
  if (args.length != 1 && args.length != 3) {
    throw ArgumentError('report.dart [before/raw after/raw] frames.jsonl.gz');
  }
  final archive = File(args.last);
  const scenes = ['list', 'table'];
  const rounds = 6;
  final lines = <String>[];
  if (args.length == 1) {
    lines.addAll(const LineSplitter().convert(utf8.decode(gzip.decode(archive.readAsBytesSync()))));
  } else {
    for (final dir in args.take(2)) {
      final files = Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
      files.sort((a, b) => a.path.compareTo(b.path));
      lines.addAll(files.map((f) => f.readAsStringSync()));
    }
  }
  final runs = <(String, String, int), List<_Row>>{};
  final versions = <String>{};
  String? environment, trajectory;
  for (final (i, line) in lines.indexed) {
    final record = jsonDecode(line) as _Row;
    final commit = record['commit'] as String;
    final scene = record['scene'] as String;
    final round = record['round'] as int;
    final key = (commit, scene, round);
    final env = jsonEncode({
      for (final name in ['sdk', 'os', 'device', 'dpr', 'hz', 'semantics']) name: record[name],
    });
    environment ??= env;
    versions.add(commit);
    if (environment != env ||
        versions.length > 2 ||
        commit != (i < scenes.length * rounds ? versions.first : versions.last) ||
        record['unit'] != 'us' ||
        runs.containsKey(key) ||
        !scenes.contains(scene) ||
        round < 0 ||
        round >= rounds) {
      throw FormatException('环境、场景或轮次不符：$key');
    }
    final frames = (record['frames'] as List).cast<_Row>();
    final offsets = jsonEncode([for (final frame in frames) frame['pixels']]);
    trajectory ??= offsets;
    if (frames.length != 138 ||
        frames.first['pixels'] != 0 ||
        frames.last['pixels'] != 14100 ||
        offsets != trajectory) {
      throw FormatException('滚动轨迹不一致：$key');
    }
    var previous = -1;
    for (final frame in frames) {
      final number = frame['id'] as int;
      if (number <= previous) throw FormatException('帧序错误：$key #$number');
      previous = number;
    }
    runs[key] = frames;
  }
  if (versions.length != 2 || runs.length != scenes.length * rounds * 2) {
    throw FormatException('需要两个版本、两种场景、各六轮，实际 ${runs.length} 组');
  }

  stderr.writeln('$environment\n${versions.first} → ${versions.last}，${runs.length} 组，单位 µs');
  stdout.writeln('scene,metric,quantile,before,after,change,lowerRounds');
  for (final scene in scenes) {
    for (final metric in ['postFrame', 'ui', 'raster']) {
      for (final q in [50, 95]) {
        // 每进程按最近秩取分位数，再取六轮中位数。另保留逐轮配对方向，避免把噪声当成收益。
        List<int> values(String commit) => List.generate(rounds, (round) {
          final frames = runs[(commit, scene, round)]!;
          final sorted = frames.map((frame) => frame[metric] as int).toList()..sort();
          return sorted[(q * sorted.length / 100).ceil() - 1];
        });
        final before = values(versions.first), after = values(versions.last);
        var lower = 0;
        for (var i = 0; i < rounds; i++) {
          if (after[i] < before[i]) lower++;
        }
        double median(List<int> v) {
          v.sort();
          return (v[rounds ~/ 2 - 1] + v[rounds ~/ 2]) / 2;
        }

        final a = median(before), b = median(after);
        stdout.writeln('$scene,$metric,p$q,$a,$b,${((b / a - 1) * 100).toStringAsFixed(1)}%,$lower/$rounds');
      }
    }
  }
  if (args.length == 3) {
    archive.createSync(exclusive: true);
    archive.writeAsBytesSync(gzip.encode(utf8.encode('${lines.join('\n')}\n')));
  }
}
