import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// 读取每进程一份的原始帧，或复算归档。输出每个场景、阶段和线程一条 JSON。
void main(List<String> args) {
  final heap = args.firstOrNull == '--heap';
  if (heap) args = args.skip(1).toList();
  if (args.isEmpty || args.length > (heap ? 2 : 3)) {
    throw ArgumentError('report.dart [--heap] <前缀 | jsonl.gz> [输出.jsonl.gz | -] [AA.jsonl.gz]');
  }
  final input = File(args.first);
  final archive = input.path.endsWith('.gz');
  // PowerShell 常把 Windows 路径与脚本中的 / 前缀拼在一起。先按文件 URI 取末段。
  final prefix = input.uri.pathSegments.last;
  final files = archive
      ? [input]
      : input.parent.listSync().whereType<File>().where((f) {
          final name = f.uri.pathSegments.last;
          return name.startsWith(prefix) && name.endsWith('.jsonl');
        }).toList();
  if (files.isEmpty) throw StateError('没有匹配的进程');
  files.sort((a, b) => a.path.compareTo(b.path));
  String fromArchive(File file) => utf8.decode(gzip.decode(file.readAsBytesSync()));
  final raw = files.map((f) => (archive ? fromArchive(f) : f.readAsStringSync()).trimRight()).join('\n');
  final reference = args.length == 3 ? (MountReport()..read(fromArchive(File(args[2])))) : null;
  final summary = heap ? MountReport.heap(raw) : (MountReport()..read(raw)).summary(reference: reference);
  for (final row in summary) {
    stdout.writeln(jsonEncode(row));
  }
  if (args.length > 1 && args[1] != '-') {
    File(args[1])
      ..createSync(exclusive: true)
      ..writeAsBytesSync(gzip.encode(utf8.encode(raw)));
  }
}

typedef _Frame = ({int ui, int raster});
typedef _Run = Map<(int, String, String), _Frame>;
typedef _Point = (int, int);

/// 输入必须包含同一物理场景的左右进程对，不允许根据耗时挑帧或补零。
final class MountReport {
  /// 堆样本不参与帧耗时。先在进程内扣空树，再在相同编号的进程对内求差。
  /// 每个四元组都是 [挂载数量, 挂载字节, GC 后数量, GC 后字节]，最后统一除以 N。
  static Iterable<Map<String, Object?>> heap(String raw) sync* {
    final groups = <String, Map<(int, String), Map<String, Map<String, List<int>>>>>{};
    final revisions = <String, String>{};
    final exclusions = <String, int>{};
    String? batch;
    for (final line in const LineSplitter().convert(raw)) {
      final input = jsonDecode(line) as Map;
      final side = input['side'] as String;
      final index = input['index'] as int;
      final rows = input['rows'] as List;
      if (index < 0 ||
          !const ['L', 'R'].contains(side) ||
          rows.length != 3 ||
          (batch ??= input['batch'] as String) != input['batch'] ||
          (revisions[side] ??= input['revision'] as String) != input['revision']) {
        throw const FormatException('堆样本批次、版本或对照不匹配');
      }
      final n = rows.first['n'] as int;
      final key = "${rows.first['pair']}:$n";
      final samples = groups[key] ??= {};
      final run = <String, Map<String, List<int>>>{};
      if (n <= 0 || samples.containsKey((index, side))) throw FormatException('重复进程或批量无效 $key');
      final order = index.isOdd ? ['div', 'flutter', 'control'] : ['control', 'flutter', 'div'];
      for (final (i, row) in rows.indexed) {
        final arm = order[i];
        final count = arm == 'div' ? n : 0;
        if (row['n'] != n ||
            row['pair'] != rows.first['pair'] ||
            row['name'] != arm ||
            row['stage'] != 'frame' ||
            row['depth'] != 0 ||
            row['reverse'] != index.isOdd ||
            row['gc'] != 0 ||
            row['beforeGC'] < 1 ||
            row['afterGC'] < 1 ||
            row['layouts'] != count) {
          throw FormatException('无效 GC、顺序或结构 $key/$index/$arm');
        }
        final classes = <String, List<int>>{};
        final sums = [0, 0, 0, 0];
        for (final entry in (row['classes'] as Map).entries) {
          final delta = List<int>.from(entry.value as List);
          if (delta.length != 4) throw const FormatException('类直方图不完整');
          for (var j = 0; j < 4; j++) {
            sums[j] += delta[j];
          }
          classes[entry.key as String] = delta;
        }
        if ((classes['RenderDiv']?[0] ?? 0) != 0) throw FormatException('组件额外创建手工盒 $key');
        for (final type in ['DivElement', '_DivBox']) {
          final values = classes[type];
          if ((values?[0] ?? 0) != count || (values?[2] ?? 0) != count) {
            throw FormatException('节点数不匹配 $type $key');
          }
        }
        if (jsonEncode(sums) != jsonEncode(row['total'])) throw FormatException('类增量之和不匹配 $key');
        classes['@total'] = sums;
        run[arm] = classes;
      }
      exclusions[key] = (exclusions[key] ?? 0) + (input['discardedGC'] as int);
      samples[(index, side)] = run;
    }
    if (groups.isEmpty) throw const FormatException('没有堆样本');
    for (final entry in groups.entries) {
      final key = entry.key;
      final runs = entry.value;
      final n = int.parse(key.split(':').last);
      final pairs = runs.length ~/ 2;
      for (var i = 0; i < runs.length; i++) {
        if (runs.length.isOdd || !runs.containsKey((i ~/ 2, i.isOdd ? 'R' : 'L'))) {
          throw FormatException('堆样本缺少配对 $key');
        }
      }
      final names = {
        for (final run in runs.values)
          for (final arm in run.values) ...arm.keys,
      }.toList()..sort();
      final results = <String, List<List<double>>>{};
      for (final type in names) {
        final columns = List.generate(5, (_) => <double>[]);
        for (var j = 0; j < 4; j++) {
          final rawValues = List.generate(5, (_) => <int>[]);
          for (var i = 0; i < pairs; i++) {
            int margin(String side, String arm) {
              final run = runs[(i, side)]!;
              return (run[arm]![type]?[j] ?? 0) - (run['control']![type]?[j] ?? 0);
            }

            final old = margin('L', 'div'), next = margin('R', 'div'), flutter = margin('R', 'flutter');
            for (final (k, value) in [old, next, next - old, flutter, next - flutter].indexed) {
              rawValues[k].add(value);
            }
          }
          for (final (k, values) in rawValues.indexed) {
            values.sort();
            columns[k].add((values[(pairs - 1) ~/ 2] + values[pairs ~/ 2]) / (2 * n));
          }
        }
        results[type] = columns;
      }
      yield {
        'case': key,
        'batch': batch,
        'versions': revisions,
        'pairs': pairs,
        'discardedGC': exclusions[key],
        'status': pairs < 5 ? '未验收' : '仅诊断',
        'columns': ['old', 'new', 'newMinusOld', 'flutter', 'newMinusFlutter'],
        'fields': ['mountedObjects', 'mountedBytes', 'liveObjects', 'liveBytes'],
        'perNode': results,
      };
    }
  }

  final _runs = <String, Map<(int, String), _Run>>{};
  final _versions = <String, String>{};
  final _configs = <String, String>{};
  final _batches = <String, String>{};
  final _limits = <String, (int, int, double)>{};
  final _experiments = <String, String>{};

  /// 逐行校验帧号、批次、正反序及计时标记确实在 UI 时间段内。
  void read(String raw) {
    final lines = const LineSplitter().convert(raw).iterator;
    final processes = <(String, int, int)>{};
    while (lines.moveNext()) {
      final header = jsonDecode(lines.current) as Map<String, dynamic>;
      final key = '${header['case']}:${header['mode']}:${header['n']}';
      final side = (header['batch'] as String).split('_').last;
      final pair = header['pair'] as int;
      final revision = header['revision'] as String;
      final rounds = header['rounds'] as int;
      final skip = header['settle'] as int;
      final cold = header['n'] == 1;
      final hz = (header['hz'] as num).toDouble();
      final run = <(int, String, String), _Frame>{};
      final group = _runs[key] ??= {};
      final config = jsonEncode([
        for (final k in [
          'fixture',
          'indicator',
          'fontWarm',
          'platform',
          'mode',
          'n',
          'rounds',
          'settle',
          'hz',
          'width',
          'height',
          'dpr',
          'semantics',
          'locale',
          if (!cold) 'arms',
        ])
          header[k],
      ]);
      final batch = header['batch'] as String;
      final fixture = header['fixture'];
      final diagnostic = fixture == 3 || fixture == 5;
      final arms = (header['arms'] as List).cast<String>();
      if (!const [2, 3, 4, 5, 6].contains(fixture) ||
          (fixture >= 4 && (header['indicator'] != 8 || header['fontWarm'] is! bool)) ||
          (fixture == 6
              ? header['platform'] != 'web' || header['engine'] != 'release'
              : header['platform'] == 'web' || header['engine'] != 'profile') ||
          header['unit'] != 'us' ||
          (!cold && header['n'] != 100) ||
          header['pid'] is! int ||
          header['pid'] <= 0 ||
          !processes.add((key, pair, header['pid'] as int)) ||
          header['platform'] == null ||
          header['semantics'] is! bool ||
          !const ['shared', 'equal', 'vary'].contains(header['mode']) ||
          !(cold ? const ['L', 'R', 'F'] : const ['L', 'R']).contains(side) ||
          !batch.endsWith('_$side') ||
          pair < 0 ||
          header['reverse'] != pair.isOdd ||
          rounds < 1 ||
          skip < 0 ||
          hz <= 0 ||
          (cold
              ? fixture != 4 ||
                    rounds != 1 ||
                    skip != 0 ||
                    header['case'] == 'list' ||
                    arms.length != 1 ||
                    arms.single != (side == 'F' ? 'flutter' : 'div')
              : diagnostic
              ? !const ['div,prepared', 'div,resolved'].contains(arms.join(',')) || header['case'] == 'list'
              : arms.join(',') != 'control,flutter,div') ||
          group.containsKey((pair, side)) ||
          (_versions[side] ??= revision) != revision ||
          (_batches[key] ??= batch.substring(0, batch.length - 2)) != batch.substring(0, batch.length - 2) ||
          (_configs[key] ??= config) != config) {
        throw FormatException('进程重复或配置不匹配: $header');
      }
      _limits[key] = (rounds, skip, hz);
      if (diagnostic) _experiments[key] = arms.last;
      group[(pair, side)] = run;
      var lastFrame = -1;
      for (var i = -skip; i < rounds; i++) {
        for (final arm in i.isOdd != pair.isOdd ? arms.reversed : arms) {
          for (final phase in [
            'mount',
            if (header['case'] == 'list' && arm != 'control') ...['scroll', 'down', 'up'],
          ]) {
            if (!lines.moveNext()) throw FormatException('缺帧 $key $i $arm $phase');
            final row = jsonDecode(lines.current) as Map<String, dynamic>;
            if (row['round'] != i ||
                row['arm'] != arm ||
                row['phase'] != phase ||
                row['frame'] is! int ||
                row['frame'] <= lastFrame ||
                row['ui'] is! int ||
                row['raster'] is! int ||
                row['offset'] is! int ||
                row['raster'] < 0 ||
                row['offset'] < 0 ||
                row['offset'] > row['ui']) {
              throw FormatException('帧标或顺序不匹配: $row');
            }
            lastFrame = row['frame'];
            if (i >= 0) run[(i, arm, phase)] = (ui: row['ui'] as int, raster: row['raster'] as int);
          }
        }
      }
    }
    if (_runs.isEmpty) throw const FormatException('缺少数据');
    for (final entry in _runs.entries) {
      final group = entry.value;
      final sides = entry.key.endsWith(':1') ? const ['L', 'R', 'F'] : const ['L', 'R'];
      if (sides.length == 3 && _versions['F'] != _versions['R']) throw const FormatException('冷启动官方侧须使用候选构建');
      if (group.length % sides.length != 0) throw const FormatException('最后一组进程不完整');
      for (var i = 0; i < group.length; i++) {
        if (!group.containsKey((i ~/ sides.length, sides[i % sides.length]))) throw const FormatException('缺少配对或反序进程');
      }
    }
  }

  /// 每条曲线只排序一次；以进程对为单位重复抽样，同一对的所有帧权重相同。
  static (double, int) _quantiles(List<_Point> sorted, List<int> weights) {
    final n = sorted.length;
    final low = (n + 1) ~/ 2, high = n ~/ 2 + 1, tail = (95 * n + 99) ~/ 100;
    var rank = 0;
    var sum = 0;
    for (final (value, pair) in sorted) {
      final next = rank + weights[pair];
      if (rank < low && next >= low) sum += value;
      if (rank < high && next >= high) sum += value;
      if (next >= tail) return (sum / 2, value);
      rank = next;
    }
    throw StateError('进程对未对齐');
  }

  /// 原始帧是旧版回归的分母；对官方另报扣同轮空树后的诊断值。
  Iterable<Map<String, Object?>> summary({MountReport? reference}) sync* {
    final self = _versions['L'] == _versions['R'];
    final calibrated = <(Object?, Object?, Object?), bool>{
      if (reference != null && reference._versions['L'] == _versions['L'] && reference._versions['R'] == _versions['L'])
        for (final row in reference.summary())
          if (row['status'] == '通过') (row['case'], row['phase'], row['thread']): row['baselineInBudget'] as bool,
    };
    for (final entry in _runs.entries) {
      final key = entry.key;
      final runs = entry.value;
      final cold = key.endsWith(':1');
      final count = runs.length ~/ (cold ? 3 : 2);
      final (rounds, skip, hz) = _limits[key]!;
      final enough = cold ? count >= 40 : count >= 10 && rounds >= 50 && skip >= 5;
      final experiment = _experiments[key];
      if (experiment != null) {
        if (!self) throw const FormatException('同进程诊断要求同一构建');
        yield* _paired(key, experiment, count, rounds, enough);
        continue;
      }
      for (final phase in [
        'mount',
        if (key.startsWith('list:')) ...['scroll', 'down', 'up'],
      ]) {
        for (final metric in ['ui', 'raster']) {
          int read(_Frame value) => metric == 'ui' ? value.ui : value.raster;
          List<_Point> samples(String side, String arm, {bool margin = false}) {
            final points = <_Point>[];
            for (var i = 0; i < count; i++) {
              final run = runs[(i, side)]!;
              for (var j = 0; j < rounds; j++) {
                final control = margin ? read(run[(j, 'control', 'mount')]!) : 0;
                points.add((read(run[(j, arm, phase)]!) - control, i));
              }
            }
            return points..sort((a, b) => a.$1.compareTo(b.$1));
          }

          final left = samples('L', 'div'), right = samples('R', 'div');
          final flutter = samples(cold ? 'F' : 'R', 'flutter');
          final ones = List<int>.filled(count, 1);
          final (l50, l95) = _quantiles(left, ones);
          final (r50, r95) = _quantiles(right, ones);
          final (f50, f95) = _quantiles(flutter, ones);
          final budget = 1e6 / hz;
          final calibratedBudget = reference?._configs[key] == _configs[key] ? calibrated[(key, phase, metric)] : null;
          final baselineInBudget = l95 <= budget;
          final left95 = <int>[];
          final changes50 = <double>[], changes95 = <double>[], cost95 = <int>[];
          final mount = !cold && phase == 'mount' && metric == 'ui';
          final divMargin = mount ? samples('R', 'div', margin: true) : null;
          final flutterMargin = mount ? samples('R', 'flutter', margin: true) : null;
          final perBatch = key.startsWith('list:') ? 10 : int.parse(key.split(':').last);
          final margins50 = <double>[], margins95 = <double>[];
          final deltas50 = <double>[], deltas95 = <double>[];
          final random = Random(20261227);
          if (enough && (cold || (l50 > 0 && l95 > 0))) {
            for (var k = 0; k < 5000; k++) {
              final weights = List<int>.filled(count, 0);
              for (var i = 0; i < count; i++) {
                weights[random.nextInt(count)]++;
              }
              final (a, b) = _quantiles(left, weights);
              final (c, d) = _quantiles(right, weights);
              if (self) left95.add(b);
              // 冷启动三侧各用一个新进程，只有第一帧；取原始分位数的差，不套批量倍数。
              if (cold) {
                final (f, g) = _quantiles(flutter, weights);
                changes50.add(c - a);
                changes95.add((d - b).toDouble());
                deltas50.add(c - f);
                deltas95.add((d - g).toDouble());
                cost95.add(d);
              } else if (a > 0 && b > 0) {
                changes50.add(c / a);
                changes95.add(d / b);
                cost95.add(d);
              }
              // 同一次抽取保留每个进程内的 C/F/D 对应关系。负样本参与排序；
              // 任一重采样分母非正就不报告该比值区间，绝不剔除不利的轮次。
              if (divMargin != null && flutterMargin != null) {
                final (f, g) = _quantiles(flutterMargin, weights);
                final (p, q) = _quantiles(divMargin, weights);
                if (f > 0) margins50.add(p / f);
                if (g > 0) margins95.add(q / g);
                deltas50.add((p - f) / perBatch);
                deltas95.add((q - g) / perBatch);
              }
            }
            cost95.sort();
            left95.sort();
          }
          final status = <String>[];
          List<double>? bounds(List<double> values) {
            if (values.length != 5000) return null;
            values.sort();
            return [values[124], values[4874]];
          }

          List<double>? interval(List<double> changes, double? limit, double point) {
            final ci = bounds(changes);
            if (ci == null) {
              status.add('未验收');
              return null;
            }
            final [lo, hi] = ci;
            if (limit != null) {
              final low = cold ? -limit : 1 / limit;
              status.add(
                // A/A 的左右标号任意，倒过来仍须稳定。不能把向下的偏差当优化。
                self && (lo < low || point < low)
                    ? '未验收'
                    : hi <= limit && point <= limit
                    ? '通过'
                    : !self && lo > limit
                    ? '失败'
                    : '未验收',
              );
            }
            return ci;
          }

          // 校准两侧对“是否在预算内”必须一致；左右标号不能改变验收方式。
          if (self && left95.length == 5000 && cost95.length == 5000) {
            bool crosses(List<int> values) => values[124] <= budget && values[4874] > budget;
            if (baselineInBudget != (r95 <= budget) || crosses(left95) || crosses(cost95)) {
              status.add('未验收');
            }
          }
          // 校准时已守住帧预算，A/B 两侧一起变慢也不能取消绝对上限。
          // 若两批旧版所处区间不同，叠加适用的检查，不能取其中更宽松的一项。
          final requireBudget = baselineInBudget || calibratedBudget == true;
          final compare = metric == 'ui' || (!cold && (!baselineInBudget || calibratedBudget == false));
          if (cold && metric == 'raster' && !requireBudget) {
            // 冷首用只约定了 UI 绝对差。旧版 raster 已超预算时不能凭空给出通过结论。
            status.add('未验收');
          }
          final ci50 = interval(
            changes50,
            !compare
                ? null
                : cold
                ? 300
                : 1.03,
            cold ? r50 - l50 : r50 / l50,
          );
          final ci95 = interval(
            changes95,
            !compare
                ? null
                : cold
                ? 750
                : 1.05,
            cold ? (r95 - l95).toDouble() : r95 / l95,
          );
          if (requireBudget && cost95.length == 5000) {
            if (cost95[124] > budget) {
              status.add(self ? '未验收' : '失败');
            } else if (cost95[4874] > budget || r95 > budget) {
              status.add('未验收');
            }
          }
          final valid = self || calibratedBudget != null;
          final pointStatus = status.contains('失败')
              ? '失败'
              : status.contains('未验收')
              ? '未验收'
              : '通过';
          final result = <String, Object?>{
            'case': key,
            'phase': phase,
            'thread': metric,
            'pairs': count,
            'rounds': rounds,
            'hz': hz,
            'batch': _batches[key],
            'calibrated': self ? null : valid,
            'calibrationInBudget': calibratedBudget,
            'baselineInBudget': baselineInBudget,
            'versions': _versions,
            'old': [l50, l95],
            'new': [r50, r95],
            'flutter': [f50, f95],
            if (cold) ...{
              'differenceUs': [r50 - l50, r95 - l95],
              'minusFlutterUs': [r50 - f50, r95 - f95],
              'minusFlutterCI50': bounds(deltas50),
              'minusFlutterCI95': bounds(deltas95),
            } else
              'ratio': [if (l50 > 0) r50 / l50, if (l95 > 0) r95 / l95],
            'ci50': ci50,
            'ci95': ci95,
            'cost95CI': cost95.length == 5000 ? [cost95[124], cost95[4874]] : null,
            'excessUs': [
              for (final p in [l95, r95]) max(0, p - budget),
            ],
            'miss60': [
              for (final side in [left, right]) side.where((v) => v.$1 > 1e6 / 60).length / side.length,
            ],
            'miss120': [
              for (final side in [left, right]) side.where((v) => v.$1 > 1e6 / 120).length / side.length,
            ],
            'missRate': [
              for (final side in [left, right]) side.where((v) => v.$1 > budget).length / side.length,
            ],
            'beforeCalibration': pointStatus,
            'status': valid ? pointStatus : '未验收',
          };
          if (divMargin != null && flutterMargin != null) {
            final empty = samples('R', 'control');
            final center = _quantiles(empty, ones).$1;
            final mad = empty.map((e) => (e.$1 - center).abs()).toList()..sort();
            final noise = (mad[(mad.length - 1) ~/ 2] + mad[mad.length ~/ 2]) / 2;
            final (f, g) = _quantiles(flutterMargin, ones);
            final (d, e) = _quantiles(divMargin, ones);
            result['controlMad'] = noise;
            final reliable = f > 0 && f >= 10 * noise && g > 0;
            result['margin'] = reliable ? [d / f, e / g] : null;
            result['marginCI50'] = reliable ? bounds(margins50) : null;
            result['marginCI95'] = reliable ? bounds(margins95) : null;
            result['official'] = result['marginCI50'] == null || result['marginCI95'] == null ? '未验收' : '仅诊断';
            result['control'] = [center, _quantiles(empty, ones).$2];
            result['flutterMargin'] = [f, g];
            result['divMargin'] = [d, e];
            result['mounted'] = perBatch;
            result['deltaPerRow'] = [(d - f) / perBatch, (e - g) / perBatch];
            result['deltaCI50'] = bounds(deltas50);
            result['deltaCI95'] = bounds(deltas95);
          }
          yield result;
        }
      }
    }
  }

  /// 同一进程、同一轮中两帧先求差，不能用两个独立分位数相减推算解析耗时。
  Iterable<Map<String, Object?>> _paired(String key, String experiment, int count, int rounds, bool enough) sync* {
    for (final thread in ['ui', 'raster']) {
      int duration(_Frame frame) => thread == 'ui' ? frame.ui : frame.raster;
      final baseline = <_Point>[], variant = <_Point>[], deltas = <_Point>[];
      for (final entry in _runs[key]!.entries) {
        final pair = entry.key.$1;
        for (var j = 0; j < rounds; j++) {
          final full = duration(entry.value[(j, 'div', 'mount')]!);
          final other = duration(entry.value[(j, experiment, 'mount')]!);
          baseline.add((full, pair));
          variant.add((other, pair));
          deltas.add((full - other, pair));
        }
      }
      final ones = List<int>.filled(count, 1);
      List<num> pairOf(List<_Point> points) {
        points.sort((a, b) => a.$1.compareTo(b.$1));
        final (median, p95) = _quantiles(points, ones);
        return [median, p95];
      }

      final diff = pairOf(deltas);
      final random = Random(20261227);
      final bootstrap = <double>[];
      if (enough) {
        for (var i = 0; i < 5000; i++) {
          final weights = List<int>.filled(count, 0);
          for (var j = 0; j < count; j++) {
            weights[random.nextInt(count)]++;
          }
          bootstrap.add(_quantiles(deltas, weights).$1);
        }
        bootstrap.sort();
      }
      yield {
        'case': key,
        'thread': thread,
        'batch': _batches[key],
        'revision': _versions['L'],
        'pairs': count,
        'rounds': rounds,
        'div': pairOf(baseline),
        experiment: pairOf(variant),
        'divMinusOther': diff,
        'ci50': enough ? [bootstrap[124], bootstrap[4874]] : null,
        'status': enough ? '仅诊断' : '未验收',
      };
    }
  }
}
