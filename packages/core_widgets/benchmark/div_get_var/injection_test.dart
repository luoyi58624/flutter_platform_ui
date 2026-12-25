import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, Style;
import 'package:flutter/foundation.dart' show debugPrintSynchronously, mapEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'heap.dart';

void main() {
  final env = Platform.environment;
  final group = env['VAR_CASE'] ?? 'inject';
  final mode = _Mode.values.byName(env['VAR_MODE'] ?? 'div');
  final count = int.parse(env['VAR_N'] ?? '100');
  final reverse = env['VAR_REVERSE'] == '1';

  testWidgets('injection / $group / ${mode.name} / $count / reverse=$reverse', (tester) async {
    if (count <= 0) throw ArgumentError.value(count, 'VAR_N');
    final bench = _Benchmark(tester, mode, count);
    final warm = _Benchmark(tester, mode, 64);
    await warm.updates(group == 'injectTiles' ? _Load.tiles : _Load.hot, warmUp: true);
    switch (group) {
      case 'inject':
        const loads = [_Load.none, _Load.cold, _Load.sparse, _Load.hot];
        for (final load in reverse ? loads.reversed : loads) {
          await bench.updates(load);
        }
      case 'injectTiles':
        await bench.updates(_Load.tiles);
      case 'heapInject':
        await bench.memory();
      default:
        throw ArgumentError.value(group, 'VAR_CASE');
    }
    expect(tester.takeException(), isNull);
  }, semanticsEnabled: false);
}

enum _Mode { div, widget, model }

enum _Load { none, cold, sparse, hot, tiles }

/// 三种方案共用同一份 13 键输入；只改首键。表和 Style 在计时前创建。
class _Palette {
  _Palette(int value) : vars = {for (final key in keys) key: key == #textColor ? value : 0};

  static const keys = [
    #textColor,
    #dividerColor,
    #iconColor,
    #bgColor,
    #cardColor,
    #white,
    #black,
    #primary,
    #secondary,
    #success,
    #info,
    #warning,
    #error,
  ];

  final Map<Object, int> vars;
  late final style = Style(vars: vars);
}

/// 整表只登记一次，每次构建从同一份表读取十个键；整表变化会唤醒全部订阅者。
class _Table extends InheritedWidget {
  const _Table(this.vars, {required super.child});

  final Map<Object, int> vars;

  @override
  bool updateShouldNotify(_Table oldWidget) => !mapEquals(oldWidget.vars, vars);
}

/// 官方按 aspect 订阅的对照，不额外实现倒排缓存或提前将变化键告诉读者。
class _Model extends InheritedModel<Object> {
  const _Model(this.vars, {required super.child});

  final Map<Object, int> vars;

  @override
  bool updateShouldNotify(_Model oldWidget) => !mapEquals(oldWidget.vars, vars);

  @override
  bool updateShouldNotifyDependent(_Model oldWidget, Set<Object> dependencies) {
    for (final key in dependencies) {
      if (oldWidget.vars[key] != vars[key]) return true;
    }
    return false;
  }
}

class _Reader extends StatelessWidget {
  const _Reader(this.bench, this.index, this.load);

  final _Benchmark bench;
  final int index;
  final _Load load;

  /// 模型每个键都通过 inheritFrom 登记；Div 同次 build 内复用 StyleContext。
  int _read(BuildContext context, int start) {
    var sum = 0;
    final end = start + 10;
    switch (bench.mode) {
      case _Mode.div:
        final scope = Div.of(context);
        for (var i = start; i < end; i++) {
          sum += scope.getVar<int>(_Palette.keys[i])!;
        }
      case _Mode.widget:
        final vars = context.dependOnInheritedWidgetOfExactType<_Table>()!.vars;
        for (var i = start; i < end; i++) {
          sum += vars[_Palette.keys[i]]!;
        }
      case _Mode.model:
        for (var i = start; i < end; i++) {
          final key = _Palette.keys[i];
          sum += InheritedModel.inheritFrom<_Model>(context, aspect: key)!.vars[key]!;
        }
    }
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    bench.builds++;
    final readers = bench.readers;
    if (readers != null) {
      final ref = readers[index] ??= WeakReference(context as Element);
      assert(identical(ref.target, context), '堆差分必须复用同一批 Element');
    }
    final hot = switch (load) {
      _Load.hot => true,
      _Load.sparse => index % 100 == 0,
      _Load.tiles => index % 10 == 0,
      _ => false,
    };
    final value = load == _Load.none ? 0 : _read(context, hot ? 0 : 1);
    bench.sum += value;
    if (load != _Load.tiles) return const SizedBox(width: 1, height: 1);
    return SizedBox(
      width: 72,
      height: 24,
      child: ColoredBox(
        color: value == 2 ? _Benchmark.dark : _Benchmark.light,
        child: Text('行 $index · $value', maxLines: 1),
      ),
    );
  }
}

class _Benchmark {
  _Benchmark(this.tester, this.mode, this.count);

  final WidgetTester tester;
  final _Mode mode;
  final int count;
  final first = _Palette(1);
  final second = _Palette(2);
  static const light = Color(0xffeeeeee), dark = Color(0xff303438);
  static const empty = SizedBox.shrink();
  List<WeakReference<Element>?>? readers;
  int builds = 0;
  int sum = 0;

  Widget _root(_Palette palette, Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: switch (mode) {
      _Mode.div => Div(style: palette.style, child: child),
      _Mode.widget => _Table(palette.vars, child: child),
      _Mode.model => _Model(palette.vars, child: child),
    },
  );

  Widget _children(_Load load) => Wrap(children: List.generate(count, (i) => _Reader(this, i, load)));

  void _emit(Map<String, Object> data) =>
      debugPrintSynchronously('GETVAR ${jsonEncode({'n': count, 'mode': mode.name, ...data})}');

  void _check(int expectedBuilds, int expectedSum) {
    expect(builds, expectedBuilds);
    expect(sum, expectedSum);
    builds = sum = 0;
  }

  /// 同一个 child 实例排除父级顺带重建；框架整表方案有意多建，实际命中数和校验和不变。
  Future<void> updates(_Load load, {bool warmUp = false}) async {
    final child = _children(load);
    final hits = switch (load) {
      _Load.hot => count,
      _Load.sparse => (count + 99) ~/ 100,
      _Load.tiles => (count + 9) ~/ 10,
      _ => 0,
    };
    final expected = mode == _Mode.widget && load != _Load.none ? count : hits;
    await tester.pumpWidget(_root(first, child));
    _check(count, hits);
    final samples = <int>[];
    final watch = Stopwatch();
    for (var i = 0; i < (warmUp ? 2 : 28); i++) {
      final root = _root(i.isEven ? second : first, child);
      watch
        ..reset()
        ..start();
      await tester.pumpWidget(root);
      watch.stop();
      if (i >= 7) samples.add(watch.elapsedMicroseconds);
      _check(expected, hits * (i.isEven ? 2 : 1));
      if (load == _Load.tiles && i == 0) {
        final tiles = tester.widgetList<ColoredBox>(find.byType(ColoredBox));
        expect(tiles.where((tile) => tile.color == dark), hasLength(hits));
      }
    }
    if (!warmUp) {
      samples.sort();
      _emit({
        'load': load.name,
        'hits': hits,
        'builds': expected,
        'frameUs': {
          'samples': samples.length,
          'p50': samples[samples.length ~/ 2],
          'p95': samples[(samples.length * .95).ceil() - 1],
        },
      });
    }
    await tester.pumpWidget(empty);
  }

  /// 每个实现使用自己的同构无订阅基线，分别检查保留宿主、整体卸载两次 GC 后的存活读者。
  Future<void> memory() async {
    final probe = HeapProbe();
    final refs = readers = List.filled(count, null);
    Future<void> snapshot(String stage, int expected) async {
      final sample = await tester.runAsync(probe.collect);
      if (sample == null) throw StateError('未获得 VM 堆快照');
      final alive = refs.where((r) => r?.target != null).length;
      expect(alive, expected);
      _emit({'stage': stage, 'alive': alive, ...sample});
    }

    await tester.pumpWidget(_root(first, empty));
    await tester.runAsync(probe.collect);
    await snapshot('empty', 0);
    await tester.pumpWidget(_root(first, _children(_Load.none)));
    _check(count, 0);
    for (final stage in ['none', 'control', 'hot']) {
      final subscribe = stage == 'hot';
      await tester.pumpWidget(_root(first, _children(subscribe ? _Load.hot : _Load.none)));
      _check(count, subscribe ? count : 0);
      await snapshot(stage, count);
    }
    await tester.pumpWidget(_root(first, empty));
    await snapshot('removed', 0);
    await tester.pumpWidget(empty);
    await snapshot('disposed', 0);
  }
}
