import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'report.dart';

void main() {
  /// 生成可手算的固定值，也可注入一种错位；只检验离线算法，不计时。
  String fixture({
    int pairs = 1,
    int rounds = 2,
    int left = 1000,
    int right = 1000,
    int leftRaster = 800,
    int rightRaster = 800,
    bool noise = false,
    bool candidate = false,
    bool skipLast = false,
    bool wrongOrder = false,
    bool wrongId = false,
    bool prepared = false,
    bool cold = false,
  }) {
    final skip = cold ? 0 : 5;
    final log = StringBuffer();
    for (var i = 0; i < pairs; i++) {
      for (final side in ['L', 'R', if (cold) 'F']) {
        if (skipLast && i == pairs - 1 && side == 'R') continue;
        final arms = cold
            ? [side == 'F' ? 'flutter' : 'div']
            : prepared
            ? ['div', 'prepared']
            : ['control', 'flutter', 'div'];
        log.writeln(
          jsonEncode({
            'fixture': prepared ? 3 : 4,
            if (!prepared) 'indicator': 8,
            if (!prepared) 'fontWarm': false,
            'batch': 'batch_$side',
            'revision': side != 'L' && candidate ? 'new' : 'old',
            'platform': 'windows',
            'unit': 'us',
            'pid': i * 3 + ['L', 'R', 'F'].indexOf(side) + 1,
            'engine': 'profile',
            'case': 'size',
            'mode': 'shared',
            'n': cold ? 1 : 100,
            'pair': i,
            'semantics': false,
            'reverse': wrongOrder ? false : i.isOdd,
            'rounds': rounds,
            'settle': skip,
            'arms': arms,
            'hz': 120,
          }),
        );
        var frame = 0;
        for (var j = -skip; j < rounds; j++) {
          for (final arm in i.isOdd != j.isOdd ? arms.reversed : arms) {
            final value = switch (arm) {
              'control' => noise && j.isOdd ? 700 : 100,
              'flutter' => 500,
              'prepared' => j.isOdd ? 1100 : 700,
              _ => side == 'L' ? left : right,
            };
            log.writeln(
              jsonEncode({
                'round': j,
                'arm': arm,
                'phase': 'mount',
                'frame': ++frame,
                'ui': j < 0 ? 30000 : value,
                'offset': wrongId ? 40000 : 1,
                'raster': side == 'L' ? leftRaster : rightRaster,
              }),
            );
          }
        }
      }
    }
    return log.toString();
  }

  MountReport read(String input) => MountReport()..read(input);

  test('Web Release 与 Windows Profile 不能互相校准或混合组对', () {
    String web(String raw) => raw
        .replaceAll('"fixture":4', '"fixture":6')
        .replaceAll('"windows"', '"web"')
        .replaceAll('"profile"', '"release"');
    final native = fixture(pairs: 10, rounds: 50);
    final candidate = read(web(fixture(pairs: 10, rounds: 50, candidate: true)));
    expect(candidate.summary(reference: read(web(native))).first['status'], '通过');
    expect(candidate.summary(reference: read(native)).first['status'], '未验收');
    expect(() => read(web(native).replaceFirst('"release"', '"profile"')), throwsFormatException);
    expect(() => read(native.replaceFirst('"windows"', '"web"')), throwsFormatException);
  });

  test('冷首用只接受每组三个新进程、零预热、各一帧，检查绝对差而非倍数', () {
    final input = fixture(pairs: 40, rounds: 1, cold: true);
    final aa = read(input);
    expect(aa.summary().first['status'], '通过');
    for (final right in [1300, 1301]) {
      final data = fixture(pairs: 40, rounds: 1, cold: true, candidate: true, right: right);
      final row = read(data).summary(reference: aa).first;
      expect(row['status'], right == 1300 ? '通过' : '失败');
      expect(row.containsKey('ratio'), isFalse);
      expect(row['differenceUs'], [right - 1000, right - 1000]);
      expect(row['ci50'], [right - 1000, right - 1000]);
      expect(row['minusFlutterUs'], [right - 500, right - 500]);
      expect(row['minusFlutterCI95'], [right - 500, right - 500]);
    }
    expect(read(fixture(pairs: 39, rounds: 1, cold: true)).summary().first['status'], '未验收');
    for (final bad in [
      fixture(pairs: 2, rounds: 1, cold: true, skipLast: true),
      fixture(rounds: 2, cold: true),
      input.replaceFirst('"settle":0', '"settle":1'),
      input.replaceFirst('"pid":3', '"pid":1'),
      input.replaceFirst('"arms":["flutter"]', '"arms":["div"]'),
      input.replaceFirst('"batch":"batch_F","revision":"old"', '"batch":"batch_F","revision":"new"'),
    ]) {
      expect(() => read(bad), throwsFormatException);
    }
  });

  test('堆比较先扣进程内基线，再按进程对求差；拒绝缺类、漏 GC 或重复的样本', () {
    String process(String side, int index) {
      final offset = index * 2 + (side == 'L' ? 1 : 2);
      Map<String, Object> arm(String name) {
        final div = name == 'div';
        final extra = div
            ? (side == 'L' ? 14 : 8)
            : name == 'flutter'
            ? 4
            : 0;
        final bytes = offset + extra;
        return {
          'name': name,
          'pair': 'sized',
          'n': 2,
          'stage': 'frame',
          'depth': 0,
          'reverse': index.isOdd,
          'gc': 0,
          'beforeGC': 1,
          'afterGC': 1,
          'layouts': div ? 2 : 0,
          'classes': {
            if (div) '_DivBox': [2, 10, 2, 10],
            if (div) 'DivElement': [2, 6, 2, 6],
            'Other': [1, bytes, 0, offset],
          },
          'total': [div ? 5 : 1, (div ? 16 : 0) + bytes, div ? 4 : 0, (div ? 16 : 0) + offset],
        };
      }

      final rows = [arm('control'), arm('flutter'), arm('div')];
      return jsonEncode({
        'batch': 'test',
        'side': side,
        'index': index,
        'revision': side,
        'discardedGC': 0,
        'rows': index.isOdd ? rows.reversed.toList() : rows,
      });
    }

    final raw = [
      for (var i = 0; i < 6; i++) ...[process('L', i), process('R', i)],
    ].join('\n');
    final row = MountReport.heap(raw).single;
    expect(row['status'], '仅诊断');
    final stats = (row['perNode'] as Map)['@total'] as List;
    expect(stats[0], [2, 15, 2, 8]);
    expect(stats[1], [2, 12, 2, 8]);
    expect(stats[2], [0, -3, 0, 0]);
    expect(stats[4], [2, 10, 2, 8]);
    for (final bad in [
      raw.replaceFirst('"gc":0', '"gc":1'),
      raw.replaceFirst('"afterGC":1', '"afterGC":0'),
      raw.replaceFirst('"DivElement"', '"OtherNode"'),
      raw.replaceFirst('"_DivBox"', '"RenderDiv"'),
      raw.replaceFirst('"total":[1,', '"total":[2,'),
      '$raw\n$raw',
      process('L', 0),
    ]) {
      expect(() => MountReport.heap(bad).toList(), throwsFormatException);
    }
  });

  test('同路径实验先在轮内求差，保留负样本，不作为回归结论', () {
    final row = read(fixture(pairs: 10, rounds: 50, prepared: true)).summary().first;
    expect(row['divMinusOther'], [100, 300]);
    expect(row['ci50'], [100, 100]);
    expect(row['status'], '仅诊断');
  });

  test('同值为 1；乘二失败；精确到未舍入的界限，不采入准备帧', () {
    final baseline = read(fixture(pairs: 10, rounds: 50));
    final sample = baseline.summary().first;
    expect(sample['old'], [1000, 1000]);
    expect(sample['ratio'], [1, 1]);
    expect(sample['ci50'], [1, 1]);
    expect(sample['ci95'], [1, 1]);
    expect(sample['margin'], [2.25, 2.25]);
    expect(sample['marginCI50'], [2.25, 2.25]);
    expect(sample['marginCI95'], [2.25, 2.25]);
    expect(sample['deltaCI50'], [5, 5]);
    expect(sample['deltaCI95'], [5, 5]);
    expect(sample['cost95CI'], [1000, 1000]);
    expect(sample['status'], '通过');
    for (final right in [1030, 1031, 2000]) {
      final report = read(fixture(pairs: 10, rounds: 50, candidate: true, right: right));
      final row = report.summary(reference: baseline).first;
      expect(row['status'], right == 1030 ? '通过' : '失败');
      if (right == 2000) expect(row['ratio'], [2, 2]);
    }
  });

  test('旧版校准守住预算后，正式对照一起变慢不能转用相对容忍度', () {
    // 120 Hz = 8333.33... µs。只改 raster；UI 应当仍能通过。
    MountReport profile(int left, int right, {bool candidate = false}) =>
        read(fixture(pairs: 10, rounds: 50, leftRaster: left, rightRaster: right, candidate: candidate));
    final reference = profile(8200, 8200);
    final slower = profile(8500, 8500, candidate: true).summary(reference: reference).toList();
    expect(slower.first['status'], '通过');
    expect(slower.last['status'], '失败');
    expect(slower.last['ratio'], [1, 1]);
    expect(slower.last['calibrationInBudget'], isTrue);
    // 已超预算的校准不能声称帧率达标，不过仍可通过相对回归检查。
    final over = profile(8500, 8500, candidate: true).summary(reference: profile(8450, 8450)).last;
    expect(over['calibrationInBudget'], isFalse);
    expect(over['status'], '通过');
    expect((over['excessUs'] as List).last, greaterThan(0));
    for (final (a, b) in [(8320, 8340), (8340, 8320)]) {
      expect(profile(a, b).summary().last['status'], '未验收');
    }
  });

  test('冷首用 raster 旧版超预算且没有适用的绝对差上限时不自动通过', () {
    final input = fixture(pairs: 40, rounds: 1, cold: true, leftRaster: 9000, rightRaster: 9000);
    expect(read(input).summary().last['status'], '未验收');
  });

  test('样本不足、缺校准、空树噪声不冒充通过', () {
    expect(read(fixture()).summary().first['status'], '未验收');
    final report = read(fixture(pairs: 10, rounds: 50, noise: true, candidate: true)).summary().first;
    expect(report['status'], '未验收');
    expect(report['margin'], isNull);
    expect(report['marginCI50'], isNull);
    expect(report['marginCI95'], isNull);
    expect(report['official'], '未验收');
  });

  test('同版向任一侧偏差过大都不是稳定的校准，不能给候选放行', () {
    final candidate = read(fixture(pairs: 10, rounds: 50, candidate: true, right: 800));
    for (final right in [900, 1100]) {
      final aa = read(fixture(pairs: 10, rounds: 50, right: right));
      expect(aa.summary().first['status'], '未验收');
      final row = candidate.summary(reference: aa).first;
      expect(row['calibrated'], isFalse);
      expect(row['beforeCalibration'], '通过');
      expect(row['status'], '未验收');
    }
  });

  test('缺一侧、漏反序、帧号错位、配置不一致或重复进程均拒收', () {
    final one = fixture();
    for (final input in [
      fixture(skipLast: true),
      fixture(pairs: 2, wrongOrder: true),
      fixture(wrongId: true),
      one.replaceFirst('"hz":120', '"hz":60'),
      one.replaceFirst('"indicator":8', '"indicator":0'),
      one.replaceFirst('"fontWarm":false', '"fontWarm":true'),
      one.replaceFirst('"frame":2', '"frame":1'),
      one.replaceFirst('"pid":2', '"pid":1'),
      one + one,
      '',
    ]) {
      expect(() => read(input), throwsFormatException);
    }
  });
}
