import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, DivElement;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';

/// Windows Release 入口。首帧后执行，计时范围只含同步构建，不含布局和绘制。
void main() {
  if (!kReleaseMode) throw StateError('请使用 Release 或运行 bench_test.dart');
  final log = File(Platform.environment['DIV_INHERITANCE_LOG']!);
  FlutterError.onError = (error) => throw error.exception;
  runApp(const SizedBox.shrink());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    try {
      final reverse = Platform.environment['DIV_INHERITANCE_REVERSE'] == '1';
      log.writeAsStringSync(jsonEncode(DivTreeBench().measure(reverse: reverse)), flush: true);
      exit(0);
    } catch (error, stack) {
      stderr.writeln('$error\n$stack');
      exit(1);
    }
  });
}

/// 使用真实 Div、普通 Builder 与相同的预建声明。两个版本分别编译，不替换 Element 或祖先查找。
class DivTreeBench {
  static const _rows = 100;
  static const _warmup = kReleaseMode ? 7 : 2;
  static const _samples = kReleaseMode ? 21 : 3;
  static const _batch = kReleaseMode ? 4096 : 128;

  final _owner = BuildOwner(focusManager: WidgetsBinding.instance.focusManager);
  final _box = RenderProxyBox();
  late final _empty = _scene(const SizedBox.shrink());
  late final _root = _empty.attachToRenderTree(_owner);
  final _watch = Stopwatch();

  RenderObjectToWidgetAdapter<RenderBox> _scene(Widget child) => .new(
    container: _box,
    child: Directionality(textDirection: .ltr, child: child),
  );

  void _put(RenderObjectToWidgetAdapter<RenderBox> scene) {
    scene.attachToRenderTree(_owner, _root);
    _owner.buildScope(_root);
  }

  void _clear() {
    _put(_empty);
    _owner.finalizeTree();
  }

  /// 输出每项预热后的批次中位数；反向进程也保留相同的阶段依赖。
  Map<String, Object> measure({bool reverse = false}) {
    const shapes = ['direct', 'padding3', 'widget', 'builder'];
    const depths = [1, 3, 10, 100];
    return {
      for (final shape in reverse ? shapes.reversed : shapes) shape: _tree(shape),
      for (final depth in reverse ? depths.reversed : depths)
        for (final div in [!reverse, reverse]) '${div ? 'div' : 'builder'}$depth': _lookup(depth, div),
    };
  }

  Widget _pad(Widget child, int count) {
    for (var i = 0; i < count; i++) {
      child = Padding(padding: .zero, child: child);
    }
    return child;
  }

  /// 先挂载，再替换等形声明并改宽，最后只换根变量、复用整棵 Column。清空和校验都不计时。
  Map<String, num> _tree(String shape) {
    var reads = 0, sum = 0;
    final reader = Builder(
      builder: (context) {
        reads++;
        sum += Div.of(context).getVar<int>(#k)!;
        return const SizedBox.shrink();
      },
    );
    Widget rows(double width) {
      final leaf = Div(style: .new(width: width));
      final branch = switch (shape) {
        'direct' => leaf,
        'padding3' => _pad(leaf, 3),
        'widget' => const SizedBox.shrink(),
        'builder' => reader,
        _ => throw ArgumentError(shape),
      };
      final row = Div(
        style: .new(width: width),
        child: branch,
      );
      return Column(children: List.filled(_rows, row));
    }

    final updated = rows(7);
    final phases = {
      'mountUs': _scene(
        Div(
          style: const .new(vars: {#k: 1}),
          child: rows(6),
        ),
      ),
      'updateUs': _scene(
        Div(
          style: const .new(vars: {#k: 1}),
          child: updated,
        ),
      ),
      'varsUs': _scene(
        Div(
          style: const .new(vars: {#k: 2}),
          child: updated,
        ),
      ),
    };
    final times = {for (final name in phases.keys) name: <int>[]};
    var elements = 0, boxes = 0, divs = 0;
    void inspect(Element e) {
      elements++;
      if (e is RenderObjectElement) boxes++;
      if (e is DivElement) {
        divs++;
        if (e.currentStyle.vars[#k] != 2) throw StateError('变量未传播至 $e');
      }
      e.visitChildElements(inspect);
    }

    for (var i = 0; i < _warmup + _samples; i++) {
      reads = sum = 0;
      for (final phase in phases.entries) {
        _watch
          ..reset()
          ..start();
        _put(phase.value);
        _watch.stop();
        if (i >= _warmup) times[phase.key]!.add(_watch.elapsedTicks);
      }
      if (i == 0) {
        inspect(_root);
        final expected = (shape == 'direct' || shape == 'padding3') ? 2 * _rows + 1 : _rows + 1;
        if (divs != expected) throw StateError('Div 数量不符：$divs / $expected');
      }
      if (shape == 'builder' && (reads != _rows * 2 || sum != _rows * 3)) {
        throw StateError('变量读者未按预期重建：$reads / $sum');
      }
      _clear();
    }
    return {
      'elements': elements,
      'renderObjects': boxes,
      for (final pair in times.entries) pair.key: _median(pair.value) * 1e6,
    };
  }

  /// 轮询八个独立宿主，先完成首次订阅。每批检查返回的宿主身份或变量值，不把裸 Div.of 当作读取。
  Map<String, double> _lookup(int depth, bool div) {
    final contexts = <Element>[];
    final hosts = <DivElement>[];
    final values = [for (var i = 1; i <= 8; i++) i];
    final reader = div ? const Div() : Builder(builder: (_) => const SizedBox.shrink());
    final branch = _pad(reader, depth - 1);
    _put(
      _scene(
        Column(
          children: [
            for (final value in values)
              Div(
                style: .new(vars: {#k: value}),
                child: branch,
              ),
          ],
        ),
      ),
    );
    void collect(Element e) {
      if (identical(e.widget, reader)) {
        contexts.add(e);
      } else if (e is DivElement) {
        hosts.add(e);
      }
      e.visitChildElements(collect);
    }

    collect(_root);
    if (hosts.length != 8 || contexts.length != 8) throw StateError('宿主或读者数量不符');
    final ticks = {'elementNs': <int>[], 'getVarNs': <int>[]};
    void sample(String name, Object? Function(Element) read, List<Object> expected, bool keep) {
      var hits = 0;
      _watch
        ..reset()
        ..start();
      for (var i = 0; i < _batch; i++) {
        final slot = i & 7;
        if (identical(read(contexts[slot]), expected[slot])) hits++;
      }
      _watch.stop();
      if (hits != _batch) throw StateError('读取结果不符：$name $hits / $_batch');
      if (keep) ticks[name]!.add(_watch.elapsedTicks);
    }

    for (var i = 0; i < _warmup + _samples; i++) {
      sample('elementNs', (e) => Div.of(e).element, hosts, i >= _warmup);
      sample('getVarNs', (e) => Div.of(e).getVar<int>(#k), values, i >= _warmup);
    }
    _clear();
    return {for (final pair in ticks.entries) pair.key: _median(pair.value) * 1e9 / _batch};
  }

  double _median(List<int> ticks) => (ticks..sort())[_samples ~/ 2] / _watch.frequency;
}
