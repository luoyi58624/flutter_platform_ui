import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show BenchmarkProbe;

void main() {
  final width = int.parse(Platform.environment['VAR_WIDTH'] ?? '13');
  final reverse = Platform.environment['VAR_MODE'] == 'reverse';
  testWidgets('虚拟列表 Div 首屏与滚入一屏 / $width 键 / reverse=$reverse', (tester) async {
    if (width < 10) throw ArgumentError.value(width, 'VAR_WIDTH', '至少 10 个键');
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cases = [for (final load in _Load.values) _ListCase(tester, load, width)];
    // 每轮新挂载整棵树。交替顺序，避免某组独占 JIT 预热或尾部开销。
    for (var round = -4; round < 15; round++) {
      for (final bench in round.isOdd != reverse ? cases.reversed : cases) {
        await bench.run(record: round >= 0);
      }
    }
    for (final bench in cases) {
      bench.report();
    }
  }, semanticsEnabled: false);
}

enum _Load { empty, inherit, ofOnly, one, ten, local, localTen }

/// 统计 RenderDiv 真正的创建次数，而不是假定每次 itemBuilder 都是新行。
class _Row extends Div {
  const _Row(this.bench, {required super.style, required super.child});

  final _ListCase bench;

  @override
  RenderDiv createRenderObject(BuildContext context) {
    bench.mounts++;
    return super.createRenderObject(context);
  }
}

class _ListCase {
  _ListCase(this.tester, this.load, int width) : keys = List.generate(width, (i) => Symbol('k$i'));

  final WidgetTester tester;
  final _Load load;
  final List<Symbol> keys;
  late final _style = load == _Load.empty
      ? const Style()
      : Style(vars: {for (var i = 0; i < keys.length; i++) keys[i]: i + 1});
  final _first = _Samples();
  final _next = _Samples();
  int mounts = 0;
  int _builds = 0;
  int _sum = 0;

  bool get _hasLocal => load == _Load.local || load == _Load.localTen;

  /// 纯继承行复用同一份行样式。局部组每行另声明一键，分别测只读局部和混读父表。
  Widget _item(BuildContext context, int index) => _Row(
    this,
    style: _hasLocal ? Style(height: 60, vars: {#local: index + 1}) : const Style(height: 60),
    child: Builder(
      builder: (context) {
        _builds++;
        switch (load) {
          case _Load.empty || _Load.inherit:
            break;
          case _Load.ofOnly:
            for (var i = 0; i < 10; i++) {
              Div.of(context);
            }
          case _Load.one:
            _sum += Div.of(context).getVar<int>(keys.first)!;
          case _Load.ten:
            for (var i = 0; i < 10; i++) {
              _sum += Div.of(context).getVar<int>(keys[i])!;
            }
          case _Load.local || _Load.localTen:
            _sum += Div.of(context).getVar<int>(#local)! - index;
            if (load == _Load.localTen) {
              for (var i = 1; i < 10; i++) {
                _sum += Div.of(context).getVar<int>(keys[i])!;
              }
            }
        }
        return const SizedBox.shrink();
      },
    ),
  );

  Future<void> run({required bool record}) async {
    final controller = ScrollController();
    final tree = Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: _style,
        child: Scroll.sliver(
          controller: controller,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          slivers: [SliverList.builder(itemCount: 10000, itemBuilder: _item)],
        ),
      ),
    );
    await _frame(_first, record, () => tester.pumpWidget(tree));
    await _frame(_next, record, () {
      controller.jumpTo(600);
      return tester.pump();
    });
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  }

  /// 计时覆盖真实构建、布局和绘制；工作量核对与卸载整棵树在计时外。
  Future<void> _frame(_Samples samples, bool record, Future<void> Function() pump) async {
    mounts = _builds = _sum = 0;
    BenchmarkProbe.reset();
    final watch = Stopwatch()..start();
    await pump();
    watch.stop();
    expect(mounts, 10);
    expect(_builds, mounts);
    final sum = switch (load) {
      _Load.one || _Load.local => 1,
      _Load.ten || _Load.localTen => 55,
      _ => 0,
    };
    expect(_sum, sum * mounts);
    expect(BenchmarkProbe.varSources, sum == 0 ? 0 : mounts);
    expect(BenchmarkProbe.buildDependencyIndexes, 0);
    expect(BenchmarkProbe.varChildWalks, 0);
    expect(BenchmarkProbe.varTableChecks, 0);
    // 首屏局部声明至多规范化一次父表，滚动时继续复用同一份基表。
    final budget = _hasLocal && identical(samples, _first) ? keys.length : 0;
    expect(BenchmarkProbe.varBaseCopies, lessThanOrEqualTo(budget));
    if (record) samples.add(watch.elapsedMicroseconds, mounts);
  }

  void report() {
    debugPrintSynchronously(
      'MOUNT ${jsonEncode({'width': _style.vars?.length ?? 0, 'load': load.name, 'first': _first.report(), 'next': _next.report()})}',
    );
  }
}

class _Samples {
  final _us = <int>[];
  Map<String, int>? _work;

  void add(int us, int mounts) {
    _us.add(us);
    final work = {
      'mounts': mounts,
      'sources': BenchmarkProbe.varSources,
      'indexes': BenchmarkProbe.buildDependencyIndexes,
      'walks': BenchmarkProbe.varChildWalks,
      'checks': BenchmarkProbe.varTableChecks,
      'copied': BenchmarkProbe.varBaseCopies,
    };
    _work ??= work;
    expect(work, _work);
  }

  Map<String, int> report() {
    _us.sort();
    return {'p50us': _us[_us.length ~/ 2], ...?_work};
  }
}
