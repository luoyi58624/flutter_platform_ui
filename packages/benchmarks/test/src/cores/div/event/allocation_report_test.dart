import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'allocation_report.dart';

void main() {
  test('分配归档必须配对，百层按实测回调核对，重采必须有 GC 依据', () {
    String archive(String name) =>
        utf8.decode(gzip.decode(File('test/src/cores/div/event/$name.jsonl.gz').readAsBytesSync()));
    final report = AllocationReport()..read(archive('allocation-before'));
    expect(() => report.read(''), throwsFormatException);
    final text = archive('allocation');
    report.read(text);
    final lines = const LineSplitter().convert(text);
    expect(lines, hasLength(5 * 2 * 2 * 29));
    expect(() => AllocationReport().read(lines.skip(1).join('\n')), throwsFormatException);
    expect(() => AllocationReport().read('${lines.first}\n$text'), throwsFormatException);

    void reject(String scene, void Function(Map) change) {
      final line = lines.firstWhere((line) => line.contains('"scene":"$scene"'));
      final row = jsonDecode(line) as List;
      change(row.last as Map);
      // 放在第一条，快速验证具体拒绝原因，而不是靠缺失其他行报错。
      final changed = '${jsonEncode(row)}\n${text.replaceFirst('$line\n', '')}';
      expect(() => AllocationReport().read(changed), throwsFormatException);
    }

    reject('raw100', (row) => row['active']['calls'][1] = 64);
    reject('rawLeaf100', (row) => row['active']['calls'][3] = 12800);
    reject('mouseConnected', (row) => row['control']['gc'] = 1);
    reject('tap10', (row) => row['count'] = 48);
    reject('twoPan', (row) {
      row['retries'] = 1;
      row['rejected'] = [
        [1, 0, 1, 1, 0, 1],
      ];
    });
  });
}
