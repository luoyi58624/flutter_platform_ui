import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'latency_report.dart';

void main() {
  test('逐帧归档须四组、五轮、逐场景完整，不能漏笔、错用回调或重用帧号', () {
    final archive = File('test/src/cores/div/event/latency.csv.gz').readAsBytesSync();
    final csv = utf8.decode(gzip.decode(archive));
    FrameReport().read(csv);
    final lines = const LineSplitter().convert(csv);
    expect(lines.length - 1, 20 * (10 * 16 + 19 * 2 * 64));
    void reject(String match, int field, String value) {
      final i = lines.indexWhere((s) => s.contains(match));
      expect(i, greaterThan(0));
      final fields = lines[i].split(',')..[field] = value;
      final broken = csv.replaceFirst(lines[i], fields.join(','));
      expect(() => FrameReport().read(broken), throwsFormatException);
    }

    const move = ',raw100,0,1,update,';
    final i = lines.indexWhere((s) => s.contains(move));
    reject(move, 5, '0'); // 重复笔号。
    reject(move, 7, '99'); // 少一层回调。
    reject(move, 10, '0'); // 回调早于输入。
    reject(move, 14, lines[i - 1].split(',')[14]); // 重用前一帧。
    reject(',listener,tap10,0,', 7, '1');
    reject(',gesture,tap10,0,', 7, '10');
    reject(',tapExit,0,', 6, 'up');
    reject(',mouseConnected,0,', 3, 'mouseTap');
    reject(',twoPan,0,', 0, '5');
    reject(',wheelConsumed,0,', 6, 'up');
    expect(() => FrameReport().read(csv.substring(0, csv.lastIndexOf(lines.last))), throwsFormatException);
  });
}
