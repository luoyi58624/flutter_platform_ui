import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, DivElement, RenderDiv;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show DivElementTestAccess;
import 'heap.dart';
import 'injection_fixture.dart';

void main() {
  // 不用 dart-define：切规模、顺序时复用同一份 Flutter 测试编译缓存。
  final group = Platform.environment['VAR_CASE'] ?? 'shared';
  final matrix = group == 'matrix' || group == 'heapMatrix';
  final count = int.parse(Platform.environment['VAR_N'] ?? (matrix ? '100' : '1000'));
  final reverse = Platform.environment['VAR_MODE'] == 'reverse';

  testWidgets('Div.getVar / $group / $count / reverse=$reverse', (tester) async {
    if (count <= 0) throw ArgumentError.value(count, 'VAR_N');
    final bench = _Benchmark(tester, count, rows: group == 'rows' || group == 'heapRows');
    await _Benchmark(tester, 64, rows: bench.rows)._warmUp();
    switch (group) {
      case 'heap' || 'heapRows' || 'heapMatrix':
        await bench.memory(matrix: matrix);
      case 'reads':
        await bench.reads(reverse);
      case 'mount':
        await bench.mount(reverse);
      case 'theme':
        // 文本与背景绘制的 JIT 成本明显高于轻叶子，在正式比较前让三种路径都跑热。
        await _Benchmark(tester, 64, rows: false).theme(!reverse, warmUp: true);
        await bench.theme(reverse);
      case 'catalog':
        // 每人只读自己的键。切首项与末项，区分表比较的短路位置与订阅扫描。
        final cases = [(_Load.none, 0), (_Load.distinct, 0), (_Load.none, count - 1), (_Load.distinct, count - 1)];
        for (final (load, key) in reverse ? cases.reversed : cases) {
          await bench.updates(load, catalogKey: key);
        }
      default:
        final loads = switch (group) {
          'shared' => [_Load.none, _Load.cold, _Load.sparse, _Load.hot],
          'wide' => [_Load.repeat, _Load.wideCold, _Load.wideHot, _Load.missing],
          'matrix' => [_Load.matrixCold, _Load.matrixSparse, _Load.matrixHot, _Load.matrixAll],
          'rows' => [_Load.none, _Load.missing, _Load.hot],
          _ => throw ArgumentError.value(group, 'VAR_CASE'),
        };
        for (final load in reverse ? loads.reversed : loads) {
          await bench.updates(load);
        }
    }
    expect(tester.takeException(), isNull);
  }, semanticsEnabled: false);
}

enum _Load {
  none,
  cold,
  sparse,
  hot,
  reads,
  repeat,
  wideCold,
  wideHot,
  missing,
  distinct,
  matrixCold,
  matrixSparse,
  matrixHot,
  matrixAll,
}

/// 固定 13 个 Symbol 键。默认只切换首键；matrixAll 同时切换前 10 键。
class _Tree {
  static const matrixWidth = 10;
  static const keys = VarPalette.keys;

  static Style style(int value, {int changed = 1}) =>
      Style(vars: {for (var i = 0; i < keys.length; i++) keys[i]: i < changed ? value : 0});

  static Widget root(Style style, Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: Div(style: style, child: child),
  );
}

class _Counters {
  int builds = 0;
  int sum = 0;
  List<WeakReference<Element>?>? readers;
}

/// 每个读者对应一个真实 Element。稳定的轻叶子只隔离订阅成本，不模拟文字排版或 GPU。
class _Reader extends StatelessWidget {
  const _Reader(this.work, this.index, this.load);

  final _Counters work;
  final int index;
  final _Load load;

  @override
  Widget build(BuildContext context) {
    work.builds++;
    final readers = work.readers;
    if (readers != null) {
      final ref = readers[index] ??= WeakReference(context as Element);
      assert(identical(ref.target, context), '堆差分必须复用同一批 Element');
    }
    if (load != _Load.none) {
      final style = Div.of(context);
      switch (load) {
        case _Load.hot || _Load.cold || _Load.sparse:
          final hot = load == _Load.hot || (load == _Load.sparse && index % 100 == 0);
          work.sum += style.getVar<int>(hot ? #textColor : #dividerColor)!;
        case _Load.reads:
          // 计时前让三种订阅源拥有同一批读者，不把首次登记算进重读。
          work.sum += style.getVar<int>(#textColor)!;
          work.sum += context.dependOnInheritedWidgetOfExactType<VarTable>()!.vars[#textColor]!;
          work.sum += InheritedModel.inheritFrom<VarModel>(context, aspect: #textColor)!.vars[#textColor]!;
        case _Load.missing:
          work.sum += style.getVar<int>(#baseWidgetsMenuBackIcon) ?? 0;
        case _Load.distinct:
          work.sum += style.getVar<int>(index)!;
        case _Load.repeat:
          for (var i = 0; i < 8; i++) {
            work.sum += style.getVar<int>(#textColor)!;
          }
        case _Load.wideCold || _Load.wideHot:
          final start = load == _Load.wideHot ? 0 : 1;
          for (var i = start; i < start + 8; i++) {
            work.sum += style.getVar<int>(_Tree.keys[i])!;
          }
        case _Load.matrixCold || _Load.matrixSparse || _Load.matrixHot || _Load.matrixAll:
          // 每人固定 10 个不同键。无关组跳过首键，稀疏组每 100 人只有一人读取首键。
          final skipFirst = load == _Load.matrixCold || (load == _Load.matrixSparse && index % 100 != 0);
          final start = skipFirst ? 1 : 0;
          for (var i = start; i < start + _Tree.matrixWidth; i++) {
            work.sum += style.getVar<int>(_Tree.keys[i])!;
          }
        case _Load.none:
          break;
      }
    }
    return const SizedBox(width: 1, height: 1);
  }
}

class _Benchmark {
  _Benchmark(this.tester, this.count, {required this.rows});

  final WidgetTester tester;
  final int count;
  final bool rows;
  final work = _Counters();
  final first = _Tree.style(1);
  final second = _Tree.style(2);
  static const empty = SizedBox.shrink();

  Widget _children(_Load load) => Wrap(
    children: List.generate(count, (i) {
      final reader = _Reader(work, i, load);
      return rows ? Div(child: reader) : reader;
    }),
  );

  void _emit(Map<String, Object> data) =>
      debugPrintSynchronously('GETVAR ${jsonEncode({'n': count, 'rows': rows, ...data})}');

  /// 只断言语义，不在 CI 中硬编码依赖主机、JIT 或 GC 状态的时间阈值。
  void _check(int builds, int sum) {
    expect(work.builds, builds);
    expect(work.sum, sum);
    work.builds = work.sum = 0;
  }

  static Map<String, int> _stats(List<int> samples) {
    samples.sort();
    return {
      'samples': samples.length,
      'p50': samples[samples.length ~/ 2],
      'p95': samples[(samples.length * .95).ceil() - 1],
    };
  }

  /// 先在小树上走完挂载、变更、重读、释放，避免第一个对照独占框架初始化。
  Future<void> _warmUp() async {
    for (final load in [_Load.hot, _Load.repeat, _Load.wideHot, _Load.missing]) {
      final child = _children(load);
      await tester.pumpWidget(_Tree.root(first, child));
      await tester.pumpWidget(_Tree.root(second, child));
      await tester.pumpWidget(empty);
    }
  }

  /// 同一棵子树、不同提交入口。帧外 setter 的采样不包含 pump；帧内则测完整 pumpWidget。
  Future<void> updates(_Load load, {int? catalogKey}) async {
    final changed = load == _Load.matrixAll ? _Tree.matrixWidth : 1;
    Style table(int value) => catalogKey == null
        ? _Tree.style(value, changed: changed)
        : Style(vars: {for (var i = 0; i < count; i++) i: i == catalogKey ? value : 0});
    final standard = catalogKey == null && changed == 1;
    final low = standard ? first : table(1);
    final high = standard ? second : table(2);
    final child = _children(load);
    final hits = switch (load) {
      _Load.hot || _Load.wideHot || _Load.repeat || _Load.matrixHot || _Load.matrixAll => count,
      _Load.sparse || _Load.matrixSparse => (count + 99) ~/ 100,
      _Load.distinct => 1,
      _ => 0,
    };
    final unit = load == _Load.repeat ? 8 : changed;
    await tester.pumpWidget(_Tree.root(low, child));
    _check(count, hits * unit);
    final host = tester.element<DivElement>(find.byType(Div).first);
    final setter = <int>[], frame = <int>[];
    final watch = Stopwatch();
    for (final inFrame in [false, true]) {
      // 偶数次切换保证帧外测完后 DivElement 与 Widget 声明重新一致。
      for (var i = 0; i < 28; i++) {
        final next = i.isEven ? high : low;
        final root = _Tree.root(next, child);
        watch
          ..reset()
          ..start();
        if (inFrame) {
          await tester.pumpWidget(root);
        } else {
          host.replaceStyleForTest(next);
        }
        watch.stop();
        if (i >= 7) (inFrame ? frame : setter).add(watch.elapsedMicroseconds);
        if (!inFrame) await tester.pump();
        _check(hits, hits * unit * (i.isEven ? 2 : 1));
      }
    }
    // 相等新表必须跳过读者；缺失的键后来出现时必须能通知到。
    await tester.pumpWidget(_Tree.root(table(1), child));
    _check(0, 0);
    if (load == _Load.missing) {
      await tester.pumpWidget(_Tree.root(Style(vars: {...first.vars!, #baseWidgetsMenuBackIcon: 3}), child));
      _check(count, count * 3);
    }
    _emit({
      'load': load.name,
      'changedKey': ?catalogKey,
      'builds': hits,
      'setterUs': _stats(setter),
      'frameUs': _stats(frame),
    });
    await tester.pumpWidget(empty);
  }

  /// 预建 Widget，反复真实挂载和卸载；轮换顺序以减小某一组独占冷启动的影响。
  Future<void> mount(bool reverse) async {
    final loads = [_Load.none, _Load.hot, _Load.wideHot];
    final times = {for (final load in loads) load: <int>[]};
    final drops = {for (final load in loads) load: <int>[]};
    final watch = Stopwatch();
    // 大树反复创建整套 Element / RenderObject，单次任务收窄到 2 次预热 + 5 次采样。
    final large = count > 2000;
    final warm = large ? 2 : 3;
    for (var i = 0; i < warm + (large ? 5 : 11); i++) {
      for (final load in i.isEven == reverse ? loads : loads.reversed) {
        final root = _Tree.root(first, _children(load));
        watch
          ..reset()
          ..start();
        await tester.pumpWidget(root);
        watch.stop();
        if (i >= warm) times[load]!.add(watch.elapsedMicroseconds);
        _check(count, load == _Load.none ? 0 : count);
        watch
          ..reset()
          ..start();
        await tester.pumpWidget(empty);
        watch.stop();
        if (i >= warm) drops[load]!.add(watch.elapsedMicroseconds);
      }
    }
    for (final load in loads) {
      _emit({'load': load.name, 'mountUs': _stats(times[load]!), 'dropUs': _stats(drops[load]!)});
    }
  }

  /// 模拟主题色回退：更新带文字的真实色块。比较逐项订阅和面板统一读取，不预设后者更快。
  Future<void> theme(bool reverse, {bool warmUp = false}) async {
    const light = Color(0xffeeeeee), dark = Color(0xff303438);
    final styles = [
      for (final color in [light, dark]) Style(vars: {...first.vars!, #bgColor: color}),
    ];
    final modes = ['static', 'perTile', 'panel'];
    for (final mode in reverse ? modes.reversed : modes) {
      Color read(BuildContext context) {
        work.builds++;
        final scope = Div.of(context);
        return scope.getVar<Color>(#currentBgColor) ?? scope.getVar<Color>(#bgColor)!;
      }

      Widget tile(int i, Color color) => Div(
        style: Style(width: 72, height: 24, bgColor: color),
        child: '行 $i',
      );
      final child = mode == 'panel'
          ? Builder(
              builder: (context) {
                final color = read(context);
                return Wrap(children: List.generate(count, (i) => tile(i, color)));
              },
            )
          : Wrap(
              children: List.generate(
                count,
                (i) => Builder(builder: (context) => tile(i, mode == 'static' ? light : read(context))),
              ),
            );
      final hits = switch (mode) {
        'static' => 0,
        'perTile' => count,
        _ => 1,
      };
      final frame = <int>[];
      for (var i = 0; i < 28; i++) {
        final root = _Tree.root(styles[i % 2], child);
        final watch = Stopwatch()..start();
        await tester.pumpWidget(root);
        watch.stop();
        if (i >= 7) frame.add(watch.elapsedMicroseconds);
        _check(hits, 0);
      }
      final colors = tester
          .renderObjectList<RenderDiv>(find.byType(Div))
          .skip(1)
          .map((r) => r.committedResolvedStyle.box.bgColor);
      expect(colors, hasLength(count));
      expect(colors, everyElement(mode == 'static' ? light : dark));
      if (!warmUp) _emit({'theme': mode, 'builds': hits, 'frameUs': _stats(frame)});
      await tester.pumpWidget(empty);
    }
  }

  /// 同一读者重复读取同一个值。官方路径也查表取到 int，不能只计找到祖先的时间。
  Future<void> reads(bool reverse) async {
    final palette = VarPalette(1);
    final vars = palette.vars;
    final child = VarTable(vars, child: VarModel(vars, child: _children(_Load.reads)));
    await tester.pumpWidget(_Tree.root(palette.style, child));
    _check(count, 3 * count);
    final context = tester.element(find.byType(_Reader).first);
    final cached = Div.of(context);
    final cases = <String, int Function()>{
      'map': () => vars[#textColor]!,
      // 只查找，不登记依赖。getElement 还需要从 Element 取回具体 Widget。
      'getElement': () =>
          (context.getElementForInheritedWidgetOfExactType<VarTable>()!.widget as VarTable).vars[#textColor]!,
      'getWidget': () => context.getInheritedWidgetOfExactType<VarTable>()!.vars[#textColor]!,
      // 每次经官方 API 读取，分别订阅整表和单键。
      'depend': () => context.dependOnInheritedWidgetOfExactType<VarTable>()!.vars[#textColor]!,
      'model': () => InheritedModel.inheritFrom<VarModel>(context, aspect: #textColor)!.vars[#textColor]!,
      'cached': () => cached.getVar<int>(#textColor)!,
      'of': () => Div.of(context).getVar<int>(#textColor)!,
      'missing': () => cached.getVar<int>(#absent) == null ? 1 : 0,
    };
    final samples = {for (final key in cases.keys) key: <int>[]};
    const batch = 10000;
    final watch = Stopwatch();
    for (var i = 0; i < 28; i++) {
      for (final key in i.isEven == reverse ? cases.keys : cases.keys.toList().reversed) {
        final read = cases[key]!;
        var sum = 0;
        watch
          ..reset()
          ..start();
        for (var j = 0; j < batch; j++) {
          sum += read();
        }
        watch.stop();
        expect(sum, batch);
        if (i >= 7) samples[key]!.add(watch.elapsedMicroseconds);
      }
    }
    for (final entry in samples.entries) {
      _emit({'read': entry.key, 'batch': batch, 'batchUs': _stats(entry.value)});
    }
    await tester.pumpWidget(empty);
  }

  /// 原位切换同一批 Element 的读取行为，去除 Widget、RenderObject 和弱引用自身的基线。
  Future<void> memory({required bool matrix}) async {
    final heap = HeapProbe();
    final readers = work.readers = List.filled(count, null);
    Future<void> snapshot(String stage) async {
      final sample = await tester.runAsync(heap.collect);
      if (sample == null) throw StateError('未获得 VM 堆快照');
      final alive = readers.where((r) => r?.target != null).length;
      _emit({'stage': stage, 'alive': alive, ...sample});
      expect(alive, switch (stage) {
        'empty' || 'removed' || 'disposed' => 0,
        _ => count,
      });
    }

    await tester.pumpWidget(_Tree.root(first, empty));
    await tester.runAsync(heap.collect);
    await snapshot('empty');
    // 第一次普通更新本身会触发 debug 框架的懒分配，在两次无订阅对照之前完成挂载。
    await tester.pumpWidget(_Tree.root(first, _children(_Load.none)));
    _check(count, 0);
    var control = false;
    for (final load in [
      _Load.none,
      _Load.none,
      if (matrix) _Load.matrixHot else if (rows) _Load.missing else ...[_Load.hot, _Load.repeat, _Load.wideHot],
    ]) {
      await tester.pumpWidget(_Tree.root(first, _children(load)));
      _check(count, switch (load) {
        _Load.hot || _Load.wideHot || _Load.matrixHot => count,
        _Load.repeat => 8 * count,
        _ => 0,
      });
      await snapshot(load == _Load.none && control ? 'control' : load.name);
      control = true;
    }
    final host = tester.renderObject<RenderDiv>(find.byType(Div).first);
    await tester.pumpWidget(_Tree.root(first, empty));
    expect(tester.renderObject<RenderDiv>(find.byType(Div)), same(host));
    await snapshot('removed');
    await tester.pumpWidget(empty);
    await snapshot('disposed');
  }
}
