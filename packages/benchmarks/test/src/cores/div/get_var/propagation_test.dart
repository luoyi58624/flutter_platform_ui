import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, DivElement;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show BenchmarkProbe, DivElementTestAccess;
import 'heap.dart';

void main() {
  final env = Platform.environment;
  final n = int.parse(env['VAR_N'] ?? '100');
  final width = int.parse(env['VAR_WIDTH'] ?? '128');
  final reverse = env['VAR_MODE'] == 'reverse';
  final heap = env['VAR_CASE'] == 'heapPropagation';
  testWidgets('Div 变量传播 / $n × $width / heap=$heap / reverse=$reverse', (tester) async {
    if (width < 12 || n < 1) throw ArgumentError('VAR_WIDTH >= 12, VAR_N >= 1');
    final bench = _Propagation(tester, n, width);
    if (heap) {
      await bench.measureHeap();
    } else {
      await _Propagation(tester, 8, width).run(_Shape.patch, warmup: true);
      for (final shape in reverse ? _Shape.values.reversed : _Shape.values) {
        await bench.run(shape);
      }
    }
    expect(tester.takeException(), isNull);
  }, semanticsEnabled: false);
}

/// 共享宿主、纯转发、局部覆盖未命中/稀疏命中/全命中、遮蔽和首键变化对照。
enum _Shape { shared, pass, patch, sparse, hot, shield, first }

class _Propagation {
  _Propagation(this.tester, this.count, this.width);

  final WidgetTester tester;
  final int count;
  final int width;
  int _builds = 0;
  int _sum = 0;

  // 改 0 号键。改变插入顺序切换最先/最后命中，避免把扫描短路当作整体提速。
  Style _rootStyle(int value, {bool first = false}) =>
      Style(vars: {if (first) 0: value, for (var i = 1; i < width; i++) i: 0, if (!first) 0: value});

  Widget _root(Style style, Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: Div(style: style, child: child),
  );

  /// 每位读者都读十个键，额外核对其独立的第 1 号局部值。
  Widget _child(_Shape shape) => Wrap(
    children: List.generate(count, (i) {
      final hit = shape == _Shape.hot || shape == _Shape.shield || (shape == _Shape.sparse && i % 100 == 0);
      final reader = Builder(
        builder: (context) {
          _builds++;
          final scope = Div.of(context);
          final start = hit ? 0 : 1;
          for (var j = start; j < start + 10; j++) {
            _sum += scope.getVar<int>(j)!;
          }
          return const SizedBox.square(dimension: 1);
        },
      );
      if (shape == _Shape.shared) return reader;
      return Div(
        style: shape == _Shape.pass ? null : Style(vars: {1: i + 1, if (shape == _Shape.shield) 0: -1}),
        child: reader,
      );
    }),
  );

  void _check(int builds, int sum) {
    expect(_builds, builds);
    expect(_sum, sum);
    _builds = _sum = 0;
  }

  void _emit(Map<String, Object> data) =>
      debugPrintSynchronously('PROP ${jsonEncode({'n': count, 'width': width, ...data})}');

  static List<int> _stats(List<int> samples) {
    samples.sort();
    return [samples[samples.length ~/ 2], samples[(samples.length * .95).ceil() - 1]];
  }

  /// 对每次提交核对构建次数、读值总和与传播范围。计时区间内不做断言。
  Future<void> run(_Shape shape, {bool warmup = false}) async {
    final low = _rootStyle(1, first: shape == _Shape.first);
    final high = _rootStyle(2, first: shape == _Shape.first);
    final child = _child(shape);
    final allLocal = count * (count + 1) ~/ 2;
    final local = shape == _Shape.pass || shape == _Shape.shared ? 0 : allLocal;
    final hits = switch (shape) {
      _Shape.hot => count,
      _Shape.sparse => (count + 99) ~/ 100,
      _ => 0,
    };
    final hitLocal = shape == _Shape.sparse
        ? hits + 100 * hits * (hits - 1) ~/ 2
        : hits == 0
        ? 0
        : allLocal;
    await tester.pumpWidget(_root(low, child));
    _check(count, local + hits - (shape == _Shape.shield ? count : 0));
    final root = tester.element<DivElement>(find.byType(Div).first);
    final visits = shape == _Shape.shared ? 0 : count;
    final setter = <int>[], frame = <int>[];
    final watch = Stopwatch();
    for (final inFrame in [false, true]) {
      for (var i = 0; i < (warmup ? 4 : 28); i++) {
        final style = i.isEven ? high : low;
        final tree = _root(style, child);
        BenchmarkProbe.reset();
        watch
          ..reset()
          ..start();
        if (inFrame) {
          await tester.pumpWidget(tree);
        } else {
          root.replaceStyleForTest(style);
        }
        watch.stop();
        if (!inFrame) await tester.pump();
        if (i >= 7) (inFrame ? frame : setter).add(watch.elapsedMicroseconds);
        _check(hits, hitLocal + hits * (i.isEven ? 2 : 1));
        expect(BenchmarkProbe.varHostVisits, visits);
        expect(BenchmarkProbe.varHostChanges, shape == _Shape.shield ? 1 : visits + 1);
      }
    }
    if (!warmup) {
      // 默认套件只锁定确定性的工作量。显式选择 propagation 可用同一入口复测旧实现。
      if (width >= 64 && Platform.environment['VAR_CASE'] == null) {
        expect(BenchmarkProbe.varTableChecks, lessThanOrEqualTo(2));
        expect(BenchmarkProbe.varBaseCopies, lessThanOrEqualTo(width));
      }
      _emit({
        'shape': shape.name,
        'visits': visits,
        'changes': BenchmarkProbe.varHostChanges,
        'checks': BenchmarkProbe.varTableChecks,
        'copied': BenchmarkProbe.varBaseCopies,
        'builds': hits,
        'setterUs': _stats(setter),
        'frameUs': _stats(frame),
      });
    }
    await tester.pumpWidget(const SizedBox.shrink());
  }

  /// 同一批带十键订阅的子宿主，在纯继承与独立局部覆盖之间切换。两侧均预留样式对象。
  Future<void> measureHeap() async {
    final probe = HeapProbe();
    final styles = List.generate(count, (i) => Style(vars: {1: i + 1}));
    final child = _child(_Shape.pass);
    await tester.pumpWidget(_root(_rootStyle(1), child));
    _check(count, 0);
    final hosts = tester.elementList<DivElement>(find.byType(Div)).skip(1).toList();
    expect(hosts, hasLength(count));
    Future<void> update(bool patch) async {
      for (var i = 0; i < count; i++) {
        hosts[i].replaceStyleForTest(patch ? styles[i] : null);
      }
      await tester.pump();
      _check(count, patch ? count * (count + 1) ~/ 2 : 0);
    }

    Future<int> sample() async => (await tester.runAsync(probe.collect))!['heapBytes']! as int;
    await update(true);
    await update(false);
    // 预热的父表可能已经持有共享副本。换成未合并过的新表，避免把这部分成本扣掉。
    await tester.pumpWidget(_root(_rootStyle(2), child));
    _check(0, 0);
    expect(tester.elementList<DivElement>(find.byType(Div)).skip(1), orderedEquals(hosts));
    await sample();
    final control = await sample();
    await update(true);
    final patched = await sample();
    await update(false);
    final restored = await sample();
    expect(styles.last.vars![1], count);
    _emit({'control': control, 'patched': patched, 'restored': restored, 'delta': patched - control});
    await tester.pumpWidget(const SizedBox.shrink());
  }
}
