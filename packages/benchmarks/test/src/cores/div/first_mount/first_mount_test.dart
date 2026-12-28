import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Service;
import 'dart:io';
import 'dart:isolate';

import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show BenchmarkProbe;
import 'cases.dart' show MountCase;

void main() {
  final env = Platform.environment;
  final pair = _Pair.values.byName(env['MOUNT_PAIR'] ?? 'leaf');
  final stage = switch (env['MOUNT_STAGE'] ?? 'frame') {
    'build' => EnginePhase.build,
    'layout' => EnginePhase.layout,
    'frame' => EnginePhase.sendSemanticsUpdate,
    final other => throw ArgumentError.value(other, 'MOUNT_STAGE'),
  };
  final heap = env['MOUNT_HEAP'] == '1';
  final defaultCount = heap ? (pair == _Pair.child ? 32 : 64) : 128;
  final n = int.parse(env['MOUNT_N'] ?? '$defaultCount');
  final depth = int.parse(env['MOUNT_DEPTH'] ?? '0');
  final reverse = env['MOUNT_ORDER'] == 'reverse';
  testWidgets('Div 首挂 / ${pair.name} / $n / $stage / heap=$heap', (tester) async {
    if ((n < 16 || n > 1000) && !(n == 1 && heap && pair == _Pair.leaf)) {
      throw ArgumentError.value(n, 'MOUNT_N', '16..1000，或在 leaf 堆模式使用 1 测首次使用');
    }
    if (depth < 0 || depth > 64) throw ArgumentError.value(depth, 'MOUNT_DEPTH', '0..64');
    tester.view.physicalSize = .new(400, n * (pair == .text ? 24.0 : 10.0));
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bench = _Mount(tester, n, pair, stage, reverse, depth);
    await bench.setUp();
    if (heap) {
      await bench.measureHeap();
    } else {
      await bench.measureTime();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    bench.body.dispose();
  }, semanticsEnabled: false);
}

/// 固定 Flutter 宿主、约束与子节点形状，比较预先创建的 const 声明。
enum _Pair {
  leaf(SizedBox(), Div()),
  emptyStyle(SizedBox(), Div(style: .new())),
  sized(SizedBox(width: 48, height: 8), Div(style: .new(width: 48, height: 8))),
  color(
    SizedBox(width: 48, height: 8, child: ColoredBox(color: MountCase.ink)),
    Div(style: .new(width: 48, height: 8, bgColor: MountCase.ink)),
  ),
  text(
    Text('Ag', style: MountCase.textStyle, textScaler: .noScaling, maxLines: 1),
    Div(style: .new(maxLines: 1), child: 'Ag'),
  ),
  child(SizedBox(child: SizedBox()), Div(child: SizedBox())),
  inherited(SizedBox(), Div());

  const _Pair(this.flutter, this.div);
  final Widget flutter;
  final Widget div;
}

class _Mount {
  _Mount(this.tester, this.n, this.pair, this.stage, this.reverse, this.depth);

  final WidgetTester tester;
  final int n;
  final _Pair pair;
  final EnginePhase stage;
  final bool reverse;
  final int depth;
  final body = ValueNotifier<Widget>(Column());
  late final _trees = {
    'control': Column(),
    'flutter': Column(children: List<Widget>.filled(n, pair.flutter)),
    'div': Column(children: List<Widget>.filled(n, pair.div)),
  };

  /// Column 常驻。每次都从空 children 切入，避免测到 const 更新复用或旧行退场。
  Future<void> setUp() async {
    Widget child = ValueListenableBuilder<Widget>(valueListenable: body, builder: (_, value, _) => value);
    if (pair == .text) {
      child = DefaultTextStyle(
        style: MountCase.textStyle,
        child: MediaQuery.withNoTextScaling(child: child),
      );
    }
    // 只加深常驻祖先，不在每行里额外构建这些 Padding。
    for (var i = 0; i < depth; i++) {
      child = Padding(padding: EdgeInsets.zero, child: child);
    }
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: pair == _Pair.inherited
            ? Div(
                style: .new(fontSize: 14, vars: {for (var i = 0; i < 13; i++) i: i}),
                child: child,
              )
            : child,
      ),
    );
    // 单节点模式只预热宿主与采样协议，不提前创建被测行的 Element。
    if (n == 1) return;
    for (final tree in _trees.values) {
      await _mount(tree);
      await _clear();
    }
  }

  Future<void> _mount(Widget tree) {
    body.value = tree;
    return tester.pump(null, stage);
  }

  /// 分阶段采样时在计时外补齐该帧，之后真正拆除所有新行再测下一组。
  Future<void> _clear() async {
    if (stage != EnginePhase.sendSemanticsUpdate) {
      tester.binding.scheduleFrame();
      await tester.pump();
    }
    body.value = Column();
    await tester.pump();
  }

  /// 按结构而不是计时阈值断言，避免把已有懒分配误报为总分配量为零。
  void _check(String name) {
    final count = name == 'div' ? n : 0;
    expect(BenchmarkProbe.cascadeTickCount, lessThanOrEqualTo(count));
    expect(BenchmarkProbe.builderBuildCount, lessThanOrEqualTo(count));
    expect(BenchmarkProbe.performLayoutCount, stage == EnginePhase.build ? 0 : count);
    expect(BenchmarkProbe.varSources, 0);
    expect(BenchmarkProbe.varBaseCopies, 0);
    expect(BenchmarkProbe.stateSourceInstantiateCount, 0);
    expect(BenchmarkProbe.focusStateInstantiateCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
    // 同一堆入口也在旧版编译。旧版每个纯色矩形有一个控制器；
    // 候选版的零分配硬断言在 matrix_test 和 mount_allocation_test。
    expect(BenchmarkProbe.paintControllerInstantiateCount, pair == .color ? anyOf(0, count) : 0);
    expect(BenchmarkProbe.textLayerInstantiateCount, pair == .text ? count : 0);
    expect(BenchmarkProbe.eventDispatcherInstantiateCount, 0);
    expect(find.byWidget(pair.div, skipOffstage: false), findsNWidgets(count));
    expect(find.byWidget(pair.flutter, skipOffstage: false), findsNWidgets(name == 'flutter' ? n : 0));
    if (stage != EnginePhase.build && name != 'control') {
      final row = name == 'div' ? pair.div : pair.flutter;
      final Size expected = switch (pair) {
        .sized || .color => const .new(48, 8),
        .text => const .new(30, 18),
        _ => .zero,
      };
      expect(tester.getSize(find.byWidget(row).first), expected);
    }
  }

  void _emit(String name, Map<String, Object?> result) {
    debugPrintSynchronously(
      'MOUNT ${jsonEncode({'pair': pair.name, 'n': n, 'stage': stage == EnginePhase.sendSemanticsUpdate ? 'frame' : stage.name, 'reverse': reverse, 'depth': depth, 'name': name, 'ticks': BenchmarkProbe.cascadeTickCount, 'builders': BenchmarkProbe.builderBuildCount, 'layouts': BenchmarkProbe.performLayoutCount, ...result})}',
    );
  }

  Future<void> measureTime() async {
    final samples = {for (final name in _trees.keys) name: <int>[]};
    final watch = Stopwatch();
    for (var i = -4; i < 15; i++) {
      for (final name in i.isOdd != reverse ? _trees.keys.toList().reversed : _trees.keys) {
        final tree = _trees[name]!;
        BenchmarkProbe.reset();
        watch
          ..reset()
          ..start();
        await _mount(tree);
        watch.stop();
        if (i >= 0) samples[name]!.add(watch.elapsedMicroseconds);
        _check(name);
        if (i == 14) {
          final times = samples[name]!..sort();
          _emit(name, {'samples': times.length, 'p50us': times[times.length ~/ 2]});
        }
        await _clear();
      }
    }
  }

  /// 采样前后都保持同一个 Flutter 进程；区间内不得出现 GC。
  Future<Map<String, dynamic>> _sample(_ProcessObserver observer, Widget tree) async {
    BenchmarkProbe.reset();
    expect(await tester.runAsync(() => observer.request('begin')), 'ready');
    await _mount(tree);
    final reply = await tester.runAsync(() => observer.request('end'));
    if (reply == null) throw tester.takeException() ?? StateError('无法读取堆概况');
    return jsonDecode(reply) as Map<String, dynamic>;
  }

  Future<void> measureHeap() async {
    // 让共享布局代码和断言先跑热，减少 JIT 优化恰好落在第一组的偏差。
    for (var i = 0; i < 6; i++) {
      for (final entry in _trees.entries) {
        if (n == 1 && entry.key != 'control') continue;
        BenchmarkProbe.reset();
        await _mount(entry.value);
        _check(entry.key);
        await _clear();
      }
    }
    final observer = await tester.runAsync(_ProcessObserver.start);
    if (observer == null) throw tester.takeException() ?? StateError('无法启动采样器');
    try {
      // 首次通信和读取类表都在基线外完成。不再为一次无用的挂载多传两份全堆直方图。
      expect(await tester.runAsync(() => observer.request('begin')), 'ready');
      for (final name in reverse ? _trees.keys.toList().reversed : _trees.keys) {
        final tree = _trees[name]!;
        var report = await _sample(observer, tree);
        if (report['gc'] != 0 && n != 1) {
          debugPrintSynchronously('丢弃 $name：B → M 区间发生 ${report['gc']} 次 GC，重新挂载一次');
          await _clear();
          report = await _sample(observer, tree);
        }
        expect(report['gc'], 0, reason: '区间内发生 GC，请重新启动测试或减小批量');
        expect(report['beforeGC'], greaterThan(0), reason: '未观测到基线 GC，不能确认空树口径');
        expect(report['afterGC'], greaterThan(0), reason: '未观测到采样后的 GC，不能确认存活口径');
        final classes = report['classes'] as Map;
        // 用实际 VM 类名核对，不把手工盒、基类或额外的第二只盒子算成组件节点。
        expect(classes['RenderDiv']?[0] ?? 0, 0);
        for (final type in ['DivElement', '_DivBox']) {
          final count = name == 'div' ? n : 0;
          expect(classes[type]?[0] ?? 0, count);
          expect(classes[type]?[2] ?? 0, count);
        }
        _check(name);
        _emit(name, report);
        await _clear();
      }
    } finally {
      await tester.runAsync(observer.close);
    }
  }
}

/// 仅在显式请求堆测量时启动 SDK 自带的独立 Dart VM。
class _ProcessObserver {
  _ProcessObserver(this.process)
    : output = StreamIterator(process.stdout.transform(utf8.decoder).transform(const LineSplitter()));

  final Process process;
  final StreamIterator<String> output;

  static Future<_ProcessObserver> start() async {
    final uri = (await Service.getInfo()).serverUri;
    if (uri == null) throw StateError('请使用 --enable-vmservice');
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root == null) throw StateError('请设置 FLUTTER_ROOT');
    final dart = '$root/bin/cache/dart-sdk/bin/${Platform.isWindows ? "dart.exe" : "dart"}';
    final process = await Process.start(dart, ['test/src/cores/div/first_mount/observer.dart']);
    process.stderr.transform(utf8.decoder).listen(debugPrintSynchronously);
    final observer = _ProcessObserver(process);
    try {
      final hello = jsonEncode({'uri': uri.toString(), 'id': Service.getIsolateId(Isolate.current)});
      if (await observer.request(hello) != 'ready') throw StateError('VM 采样器握手失败');
    } catch (_) {
      await observer.close(checkExit: false);
      rethrow;
    }
    return observer;
  }

  Future<String> request(String command) async {
    process.stdin.writeln(command);
    if (!await output.moveNext().timeout(const Duration(seconds: 3))) throw StateError('采样进程已退出');
    return output.current;
  }

  Future<void> close({bool checkExit = true}) async {
    try {
      await process.stdin.close();
    } on IOException {
      // 采样器提前退出时管道可能已关闭，仍需回收退出状态。
    } finally {
      await output.cancel();
    }
    final code = await process.exitCode.timeout(const Duration(seconds: 2));
    if (checkExit) expect(code, 0);
  }
}
