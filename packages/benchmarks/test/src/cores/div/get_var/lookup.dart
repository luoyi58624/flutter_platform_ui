import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, DivElement, StyleContext;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/widgets.dart';

/// 桌面 Release 入口。首帧完成后才计时，使用与 flutter_test 相同的组件和查找逻辑。
void main() {
  if (!kReleaseMode) throw StateError('请使用 Release 或运行 lookup_test.dart');
  final log = File(Platform.environment['DIV_LOOKUP_LOG']!);
  final bench = DivLookup();
  runApp(bench.tree);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    try {
      log.writeAsStringSync(bench.measure().join('\n'), flush: true);
      exit(0);
    } catch (error, stack) {
      log.writeAsStringSync('$error\n$stack', flush: true);
      exit(1);
    }
  });
}

/// 对比查找最近宿主的成本；不读取变量或登记依赖。
class DivLookup {
  final _root = GlobalKey();

  /// 同一深度的两个读者之间，唯一的树形差别是是否挂载了继承作用域。
  Widget get tree {
    // 两边复用声明，独立挂载。第 1 层是直接父级，额外测第 101 层（中间隔 100 个 Padding）。
    Widget chain = const Padding(padding: .zero);
    for (var i = 0; i < 100; i++) {
      chain = Padding(padding: .zero, child: chain);
    }
    return Directionality(
      textDirection: .ltr,
      child: Column(
        key: _root,
        children: [
          Div(child: chain),
          _BareDiv(child: chain),
        ],
      ),
    );
  }

  /// 在计时前验证真实层数，计时后逐批核对宿主身份；Release 下也执行这些检查。
  List<String> measure() {
    final outside = _root.currentContext!;
    final hosts = <DivElement>[];
    outside.visitChildElements((element) => hosts.add(element as DivElement));
    final [scopeHost, walkHost] = hosts;
    final scope = _readers(scopeHost);
    final walk = _readers(walkHost);
    if (scope.length != 101 || walk.length != 101 || Div.maybeOf(walk.first) != null) {
      throw StateError('读者数量或无注入分支不符合预期');
    }

    final cases = <({_Probe scope, _Probe walk})>[];
    for (var i = 0; i < walk.length; i++) {
      final a = scope[i], b = walk[i];
      if (a.depth - scopeHost.depth != i + 2 || b.depth - walkHost.depth != i + 1) {
        throw StateError('第 ${i + 1} 层应仅注入分支多一个 Scope');
      }
      cases.add((
        // 只做一次真实宿主查找，不计 Div.of 在 Debug 下额外的祖先断言。
        scope: .new(() => StyleContext(a).element, scopeHost),
        walk: .new(() => _BareDiv.nearest(b), walkHost),
      ));
    }

    // 两棵分支之外没有 Div。未命中要一路遍历到根，单列，不混入命中曲线。
    var ancestors = 0;
    outside.visitAncestorElements((_) {
      ancestors++;
      return true;
    });
    cases.add((scope: .new(() => Div.maybeOf(outside), null), walk: .new(() => _BareDiv.nearest(outside), null)));

    final reverse = Platform.environment['DIV_LOOKUP_REVERSE'] == '1';
    for (var round = 0; round < 28; round++) {
      // 深度顺序每轮反转，路径顺序每两轮反转，避免两者绑定。
      for (final pair in round.isEven == reverse ? cases.reversed : cases) {
        final (first, second) = (round ~/ 2).isEven == reverse ? (pair.walk, pair.scope) : (pair.scope, pair.walk);
        first.sample(round >= 7);
        second.sample(round >= 7);
      }
    }
    return [
      for (final (i, pair) in cases.indexed)
        jsonEncode({
          if (i < walk.length) 'depth': i + 1 else 'missAncestors': ancestors,
          'batch': _Probe.batch,
          'scopeNs': pair.scope.medianNs,
          'walkNs': pair.walk.medianNs,
        }),
    ];
  }

  List<Element> _readers(DivElement host) {
    final readers = <Element>[];
    void visit(Element node) {
      if (node.widget is Padding) readers.add(node);
      node.visitChildElements(visit);
    }

    host.visitChildElements(visit);
    return readers;
  }
}

/// 仅基准分支跳过作用域；仍查找真实 DivElement，不用 Widget 类型或 RenderObject 代替。
class _BareDiv extends Div {
  const _BareDiv({required super.child});

  @override
  DivElement createElement() => _BareElement(this);

  static DivElement? nearest(BuildContext context) {
    DivElement? result;
    context.visitAncestorElements((ancestor) {
      if (ancestor is! DivElement) return true;
      result = ancestor;
      return false;
    });
    return result;
  }
}

class _BareElement extends DivElement {
  _BareElement(super.widget);

  @override
  Element? updateChild(Element? child, Widget? newWidget, Object? newSlot) {
    if (newWidget is InheritedTheme && identical(newWidget.child, widget.child)) newWidget = newWidget.child;
    return super.updateChild(child, newWidget, newSlot);
  }
}

/// 两条路径共用计时循环。每批停表后验证全部结果，不用机器相关的时间阈值判定通过。
class _Probe {
  _Probe(this.read, this.expected);

  static const batch = 2000;
  final Object? Function() read;
  final DivElement? expected;
  final _ticks = <int>[];
  final _watch = Stopwatch();

  void sample(bool keep) {
    var hits = 0;
    _watch
      ..reset()
      ..start();
    for (var i = 0; i < batch; i++) {
      if (identical(read(), expected)) hits++;
    }
    _watch.stop();
    if (hits != batch) throw StateError('宿主不匹配：$hits / $batch');
    if (keep) _ticks.add(_watch.elapsedTicks);
  }

  double get medianNs {
    _ticks.sort();
    return _ticks[_ticks.length ~/ 2] * 1e9 / _watch.frequency / batch;
  }
}
