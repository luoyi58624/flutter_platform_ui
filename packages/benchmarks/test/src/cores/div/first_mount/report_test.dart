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
    bool noise = false,
    bool candidate = false,
    bool skipLast = false,
    bool wrongOrder = false,
    bool wrongId = false,
    bool prepared = false,
  }) {
    final arms = prepared ? ['div', 'prepared'] : ['control', 'flutter', 'div'];
    final log = StringBuffer();
    for (var i = 0; i < pairs; i++) {
      for (final side in ['L', 'R']) {
        if (skipLast && i == pairs - 1 && side == 'R') continue;
        log.writeln(
          jsonEncode({
            'fixture': prepared ? 3 : 4,
            if (!prepared) 'indicator': 8,
            if (!prepared) 'fontWarm': false,
            'batch': 'batch_$side',
            'revision': side == 'R' && candidate ? 'new' : 'old',
            'platform': 'windows',
            'unit': 'us',
            'pid': i * 2 + (side == 'L' ? 1 : 2),
            'engine': 'profile',
            'case': 'size',
            'mode': 'shared',
            'n': 100,
            'pair': i,
            'semantics': false,
            'reverse': wrongOrder ? false : i.isOdd,
            'rounds': rounds,
            'settle': 5,
            'arms': arms,
            'hz': 120,
          }),
        );
        var frame = 0;
        for (var j = -5; j < rounds; j++) {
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
                'raster': 800,
              }),
            );
          }
        }
      }
    }
    return log.toString();
  }

  MountReport read(String input) => MountReport()..read(input);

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
      one + one,
      '',
    ]) {
      expect(() => read(input), throwsFormatException);
    }
  });
}
