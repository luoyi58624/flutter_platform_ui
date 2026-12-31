import 'dart:math';

import 'package:core_widgets/src/cores/div/style/internal/state/vars_dependents.dart';
import 'package:flutter/foundation.dart' show Diagnosticable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'var_bucket.dart' as var_bucket;

/// 帧外同步派发只需要读者身份和标脏入口；直接记录请求，不让框架合并重复通知。
class _Reader extends Fake with Diagnosticable implements Element {
  _Reader(this.id, this.marks);

  final int id;
  final List<int> marks;

  @override
  bool get mounted => true;

  @override
  InheritedElement? getElementForInheritedWidgetOfExactType<T extends InheritedWidget>() => null;

  @override
  void markNeedsBuild() => marks.add(id);
}

class _Value {
  _Value(this.key, this.comparisons);

  final int key;
  final List<int> comparisons;

  @override
  bool operator ==(Object other) {
    comparisons[key]++;
    return other is _Value && key == other.key;
  }

  @override
  int get hashCode => key;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('var_bucket', var_bucket.main);

  test('固定种子混合订阅、移除、重挂和重新收集，逐次与读者键集合全扫描对照', () {
    final random = Random(0x7121);
    final marks = <int>[];
    final readers = List.generate(100, (i) => _Reader(i, marks));
    final subscriptions = List.generate(readers.length, (_) => <int>{});
    var vars = <Object, Object>{for (var k = 0; k < 70; k++) k: 1};
    final source = VarsBuildDependents(vars);

    void read(int i, int key) {
      subscriptions[i].add(key);
      source.register(readers[i], key);
    }

    void commit(Map<Object, Object> next, int step) {
      final expected = <int>[];
      for (var i = 0; i < readers.length; i++) {
        final keys = subscriptions[i];
        if (keys.any((k) => vars[k] != next[k] || vars[k].runtimeType != next[k].runtimeType)) {
          expected.add(i);
          keys.clear();
        }
      }
      marks.clear();
      source.notifyCommit(next);
      expect(marks..sort(), expected, reason: '第 $step 次提交');
      vars = next;
    }

    for (var i = 0; i < readers.length; i++) {
      read(i, 0);
      read(i, i % 10 + 1);
      if (i % 7 == 0) {
        for (var k = 0; k <= 64; k++) {
          read(i, k);
        }
      }
    }
    commit({...vars, 64: 1.0}, 0);
    for (var step = 1; step <= 80; step++) {
      // 只让部分命中者重读，其他人停读；回调补读不覆盖已收集的键。
      for (final i in marks) {
        if (random.nextInt(5) == 0) continue;
        read(i, 0);
        read(i, random.nextInt(70));
      }
      for (var j = 0; j < 16; j++) {
        final i = random.nextInt(readers.length);
        if (random.nextInt(4) == 0) {
          source.removeBuildDependent(readers[i]);
          subscriptions[i].clear();
          if (random.nextBool()) continue;
        }
        final key = random.nextInt(70);
        read(i, key);
        read(i, key);
      }
      final next = {...vars};
      if (step % 8 == 0) next[0] = step;
      for (var j = 0; j < step % 5; j++) {
        final key = random.nextInt(70);
        if (random.nextBool()) {
          next.remove(key);
        } else {
          next[key] = random.nextBool() ? 1 : 1.0;
        }
      }
      commit(next, step);
    }
    marks.clear();
    source.dispose();
    source.register(readers.first, #after);
    source.notifyCommit({#after: 1});
    expect(marks, isEmpty);
  });

  test('1024 人稀疏单桶与多桶命中，整批重读、缩容和补位后不串通知', () {
    final marks = <int>[];
    final readers = List.generate(1024, (i) => _Reader(i, marks));
    final all = List.generate(readers.length, (i) => i);
    var vars = <Object, Object>{};
    final source = VarsBuildDependents(vars);
    void listen(Iterable<int> indices, Object key) {
      for (final i in indices) {
        source.register(readers[i], key);
      }
    }

    void check(Map<Object, Object> patch, Iterable<int> expected) {
      marks.clear();
      vars = {...vars, ...patch};
      source.notifyCommit(vars);
      expect(marks..sort(), [for (final i in expected) readers[i].id]..sort());
    }

    // 先占满 32 个块，再加入两个跨块且部分重叠的稀疏集合。
    listen(all, #all);
    final a = {for (var i = 31; i < 1024; i += 64) i, 1023};
    final b = {
      for (var i = 31; i < 1024; i += 128) ...[i, i + 1],
    };
    listen(a, #a);
    listen(b, #b);
    check({#a: 1}, a);
    listen(a, #a);
    listen(b, #b);
    check({#a: 2, #b: 1}, {...a, ...b});
    listen({...a, ...b}, #all);
    check({#all: 1}, all);
    listen(all, #next);
    check({#all: 2, #a: 3, #b: 2}, []);

    // 保留高低位四人。新读者用不同身份补回空槽，只有其中一半加入原桶。
    const kept = {31, 32, 512, 1023};
    for (final i in all) {
      if (!kept.contains(i)) source.removeBuildDependent(readers[i]);
    }
    for (final i in all.reversed) {
      if (kept.contains(i)) continue;
      readers[i] = _Reader(1024 + i, marks);
      source.register(readers[i], i.isOdd ? #next : #fresh);
    }
    check({#next: 1}, all.where((i) => kept.contains(i) || i.isOdd));
    check({#fresh: 1}, all.where((i) => !kept.contains(i) && i.isEven));
    source.dispose();
  });

  testWidgets('延期途中压缩槽号、跨 30 键退订及复用，旧基线只发给仍然命中的读者', (tester) async {
    final marks = <int>[];
    final readers = List.generate(256, (i) => _Reader(i, marks));
    final source = VarsBuildDependents({31: 1, 63: 1});
    for (final reader in readers) {
      source.register(reader, #common);
    }
    for (var k = 0; k < 64; k++) {
      source.register(readers.last, k);
    }
    source.register(readers[254], 31);
    source.register(readers.first, 63);
    final replacement = _Reader(256, marks);
    await tester.pumpWidget(
      LayoutBuilder(
        builder: (context, constraints) {
          source.notifyCommit({31: 2, 63: 2});
          for (final reader in readers.take(254)) {
            source.removeBuildDependent(reader);
          }
          source.register(replacement, 63);
          // 31 恢复，63 保持新值。补位者没有看到 63 的旧值，不能收到旧通知。
          source.notifyCommit({31: 1, 63: 2});
          expect(marks, isEmpty);
          return const SizedBox.shrink();
        },
      ),
    );
    expect(marks, [255]);
    marks.clear();
    source.notifyCommit({31: 2, 63: 3});
    expect(marks..sort(), [254, 256]);
    source.dispose();
  });

  test('百人交错读取相同十键，无关键变化时每个订阅值最多比较一次', () {
    final comparisons = List.filled(10, 0);
    final marks = <int>[];
    // 首键变化让整表判等立即短路；其余键均用等值新对象，不能靠 identical 跳过。
    Map<Object, Object> table(int version) => {
      #unread: version,
      for (var k = 0; k < 10; k++) k: _Value(k, comparisons),
    };
    final source = VarsBuildDependents(table(0));
    for (var i = 0; i < 100; i++) {
      final reader = _Reader(i, marks);
      for (var j = 0; j < 10; j++) {
        source.register(reader, (i + j) % 10);
      }
    }
    source.notifyCommit(table(1));
    expect(marks, isEmpty);
    expect(comparisons, everyElement(lessThanOrEqualTo(1)));
    source.notifyCommit(table(1)..remove(4));
    expect(marks..sort(), List.generate(100, (i) => i));
    source.dispose();
  });
}
