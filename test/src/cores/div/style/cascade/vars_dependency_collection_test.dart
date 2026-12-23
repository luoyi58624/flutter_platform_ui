import '../../support/el_finders.dart' show ElTextFinders;

import 'package:base_ui/base_ui.dart' show ElText, ElInheritedVars, ElStyle, ElView;
import 'package:base_ui/src/cores/div/render/view.dart' show ElRenderView;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(GlobalKey key, Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: ElView(
      key: key,
      style: const ElStyle(vars: {'a': 1, 'b': 1}),
      child: child,
    ),
  ),
);

void _setVars(ElRenderView source, {num a = 1, int b = 1}) {
  source.style = ElStyle(vars: {'a': a, 'b': b});
}

void main() {
  test('声明和继承都区分等值数字的类型，等值同类型仍复用缓存', () {
    final first = ElStyle(vars: {'a': 1, 'b': 2});
    final reordered = ElStyle(vars: {'b': 2, 'a': 1});
    final changed = ElStyle(vars: {'a': 1.0, 'b': 2});
    expect(first, reordered);
    expect(first.hashCode, reordered.hashCode);
    expect(first, isNot(changed));

    final parent = ElInheritedVars(first.vars!);
    final next = ElInheritedVars(changed.vars!);
    expect(parent.merge({'a': 1}), same(parent));
    expect(parent.merge({'a': 1.0}).map['a'], isA<double>());
    expect(next.merge({'a': 1}).map['a'], isA<int>());
    expect(next.stabilize(parent), same(next));
    expect(parent.stabilize(next), same(parent));
    final equal = ElInheritedVars(reordered.vars!);
    expect(equal.stabilize(parent), same(parent));
    expect(equal.hashCode, parent.hashCode);
  });

  test('变量键按 Map 查找，集合值使用自身的相等规则', () {
    final key = [1];
    final items = <int>[];
    final first = ElStyle(vars: {key: items});
    expect(first, ElStyle(vars: {key: items}));
    final otherKey = [1];
    expect(first, isNot(ElStyle(vars: {otherKey: items})));
    expect(first, isNot(ElStyle(vars: {key: <int>[]})));
    expect(first, isNot(ElStyle(vars: {key: <double>[]})));
  });

  testWidgets('仅类型变化也按键重建，其他键同时变化时仍通知', (tester) async {
    final key = GlobalKey();
    final seen = <Object?>[];
    var otherBuilds = 0;
    late BuildContext reader;
    await tester.pumpWidget(
      _host(
        key,
        Row(
          children: [
            Builder(
              builder: (context) {
                reader = context;
                seen.add(ElView.of(context).getVar<Object>('a'));
                return SizedBox.shrink();
              },
            ),
            Builder(
              builder: (context) {
                otherBuilds++;
                ElView.of(context).getVar<int>('b');
                return SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );
    final source = tester.renderObject<ElRenderView>(find.byKey(key));
    _setVars(source, a: 1.0);
    await tester.pump();
    expect(seen, [isA<int>(), isA<double>()]);
    expect(otherBuilds, 1);
    expect(() => ElView.of(reader).getVar<int>('a'), throwsA(isA<TypeError>()));

    _setVars(source, a: 1, b: 2);
    await tester.pump();
    expect(seen, [isA<int>(), isA<double>(), isA<int>()]);
    expect(otherBuilds, 2);
    expect(ElView.of(reader).getVar<double>('a'), isA<double>());
  });

  testWidgets('子层同值覆盖仍遮蔽父层的类型变化，移除后恢复继承', (tester) async {
    final key = GlobalKey();
    final childKey = GlobalKey();
    final seen = <Object?>[];
    await tester.pumpWidget(
      _host(
        key,
        ElView(
          key: childKey,
          child: Builder(
            builder: (context) {
              seen.add(ElView.of(context).getVar<Object>('a'));
              return SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    final parent = tester.renderObject<ElRenderView>(find.byKey(key));
    final child = tester.renderObject<ElRenderView>(find.byKey(childKey));
    child.style = ElStyle(vars: {'a': 1});
    _setVars(parent, a: 1.0);
    await tester.pump();
    expect(seen, [isA<int>()]);
    child.style = null;
    await tester.pump();
    expect(seen, [isA<int>(), isA<double>()]);
    _setVars(parent);
    await tester.pump();
    expect(seen, [isA<int>(), isA<double>(), isA<int>()]);
  });

  testWidgets('变量按 double 读取整数不改变原值，类型错误与缺失分开处理', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: ElView(
          style: const ElStyle(vars: {'width': 300, 'ratio': 1.5}),
          child: SizedBox(key: key),
        ),
      ),
    );
    final style = ElView.of(key.currentContext!);
    expect(style.getVar<double>('width'), isA<double>().having((v) => v, 'width', 300.0));
    expect(style.getVar<Object>('width'), isA<int>());
    expect(style.getVar<double>('missing'), isNull);
    expect(() => style.getVar<int>('ratio'), throwsA(isA<TypeError>()));
    expect(
      () => style.getVar<String>('width'),
      throwsA(
        isA<TypeError>().having((e) => e.toString(), 'message', stringContainsInOrder(['width', 'String', 'int'])),
      ),
    );
  });

  testWidgets('跨帧普通回调读取一个变量不会撤销其他构建依赖', (tester) async {
    final key = GlobalKey();
    late BuildContext readerContext;
    int? value;
    var builds = 0;
    final reader = Builder(
      builder: (context) {
        readerContext = context;
        builds++;
        final style = ElView.of(context);
        style.getVar<int>('a');
        value = style.getVar<int>('b');
        return ElText('$value');
      },
    );
    await tester.pumpWidget(_host(key, reader));
    final source = tester.renderObject<ElRenderView>(find.byKey(key));
    final baseline = builds;

    final timestamp = tester.binding.currentSystemFrameTimeStamp;
    tester.binding.scheduleFrame();
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.currentSystemFrameTimeStamp, greaterThan(timestamp));
    expect(ElView.of(readerContext).getVar<int>('a'), 1);
    _setVars(source, b: 2);
    await tester.pump();

    expect(value, 2);
    expect(builds, baseline + 1);
    expect(find.elText('2'), findsOneWidget);
  });

  testWidgets('本源通知引起的构建会移除弃用键，同一时间戳也重新收集', (tester) async {
    final key = GlobalKey();
    var readB = true;
    var builds = 0;
    await tester.pumpWidget(
      _host(
        key,
        Builder(
          builder: (context) {
            builds++;
            final style = ElView.of(context);
            style.getVar<int>('a');
            if (readB) style.getVar<int>('b');
            return const SizedBox(width: 10, height: 10);
          },
        ),
      ),
    );
    final source = tester.renderObject<ElRenderView>(find.byKey(key));
    final timestamp = tester.binding.currentSystemFrameTimeStamp;
    final baseline = builds;

    readB = false;
    _setVars(source, a: 2);
    await tester.pump();
    expect(tester.binding.currentSystemFrameTimeStamp, timestamp);
    expect(builds, baseline + 1);

    _setVars(source, a: 2, b: 2);
    await tester.pump();
    expect(builds, baseline + 1);
  });

  testWidgets('外部构建停止读取全部变量后，旧键最多触发一次校准构建', (tester) async {
    final key = GlobalKey();
    late StateSetter rebuild;
    var readsVariables = true;
    var builds = 0;
    await tester.pumpWidget(
      _host(
        key,
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            builds++;
            if (readsVariables) {
              final style = ElView.of(context);
              style.getVar<int>('a');
              style.getVar<int>('b');
            }
            return const SizedBox(width: 10, height: 10);
          },
        ),
      ),
    );
    final source = tester.renderObject<ElRenderView>(find.byKey(key));

    rebuild(() => readsVariables = false);
    await tester.pump(const Duration(milliseconds: 16));
    final afterExternalBuild = builds;

    _setVars(source, b: 2);
    await tester.pump();
    expect(builds, inInclusiveRange(afterExternalBuild, afterExternalBuild + 1));
    final afterCalibration = builds;

    _setVars(source, b: 3);
    await tester.pump();
    _setVars(source, a: 2, b: 4);
    await tester.pump();
    expect(builds, afterCalibration);
  });

  testWidgets('读者已经 dirty 时通知仍由已安排的构建重新收集依赖', (tester) async {
    final key = GlobalKey();
    late StateSetter rebuild;
    var readB = true;
    var builds = 0;
    await tester.pumpWidget(
      _host(
        key,
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            builds++;
            final style = ElView.of(context);
            style.getVar<int>('a');
            if (readB) style.getVar<int>('b');
            return const SizedBox(width: 10, height: 10);
          },
        ),
      ),
    );
    final source = tester.renderObject<ElRenderView>(find.byKey(key));
    final baseline = builds;

    rebuild(() => readB = false);
    _setVars(source, a: 2);
    await tester.pump();
    expect(builds, baseline + 1);

    _setVars(source, a: 2, b: 2);
    await tester.pump();
    expect(builds, baseline + 1);
  });

  testWidgets('通知后构建前的回调读取不会丢失随后构建读取的其他键', (tester) async {
    final key = GlobalKey();
    late BuildContext readerContext;
    int? value;
    var builds = 0;
    await tester.pumpWidget(
      _host(
        key,
        Builder(
          builder: (context) {
            readerContext = context;
            builds++;
            final style = ElView.of(context);
            style.getVar<int>('a');
            value = style.getVar<int>('b');
            return ElText('$value');
          },
        ),
      ),
    );
    final source = tester.renderObject<ElRenderView>(find.byKey(key));
    final baseline = builds;

    _setVars(source, a: 2);
    expect(ElView.of(readerContext).getVar<int>('a'), 2);
    _setVars(source, a: 3);
    await tester.pump();
    expect(builds, baseline + 1);

    _setVars(source, a: 3, b: 2);
    await tester.pump();
    expect(value, 2);
    expect(builds, baseline + 2);
  });

  testWidgets('LayoutBuilder 的布局构建同样重新收集本源依赖', (tester) async {
    final key = GlobalKey();
    var readB = true;
    var builds = 0;
    await tester.pumpWidget(
      _host(
        key,
        SizedBox(
          width: 40,
          height: 40,
          child: LayoutBuilder(
            builder: (context, constraints) {
              builds++;
              final style = ElView.of(context);
              style.getVar<int>('a');
              if (readB) style.getVar<int>('b');
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    final source = tester.renderObject<ElRenderView>(find.byKey(key));
    final baseline = builds;

    readB = false;
    _setVars(source, a: 2);
    await tester.pump();
    expect(builds, baseline + 1);

    _setVars(source, a: 2, b: 2);
    await tester.pump();
    expect(builds, baseline + 1);
  });

  for (final (restore, next) in [(false, 2), (true, 2), (false, 1.0), (true, 1.0)]) {
    final scenario = restore ? '延期期间回调读新值后恢复旧值仍取消通知，并保留原订阅' : '延期期间回调读到新值不能取消界面仍需要的构建';
    testWidgets('$scenario (1 → $next)', (tester) async {
      final key = GlobalKey();
      final layoutWork = ValueNotifier<VoidCallback?>(null);
      addTearDown(layoutWork.dispose);
      late BuildContext readerContext;
      num? value;
      num? callbackValue;
      var builds = 0;
      await tester.pumpWidget(
        _host(
          key,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (context) {
                  readerContext = context;
                  builds++;
                  value = ElView.of(context).getVar<num>('a');
                  return ElText('$value');
                },
              ),
              SizedBox(
                width: 1,
                height: 1,
                child: ValueListenableBuilder<VoidCallback?>(
                  valueListenable: layoutWork,
                  builder: (context, action, child) => LayoutBuilder(
                    builder: (context, constraints) {
                      action?.call();
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      final source = tester.renderObject<ElRenderView>(find.byKey(key));
      final baseline = builds;
      var ran = false;
      layoutWork.value = () {
        if (ran) return;
        ran = true;
        _setVars(source, a: next);
        callbackValue = ElView.of(readerContext).getVar<num>('a');
        if (restore) _setVars(source);
      };

      await tester.pump();
      expect(callbackValue, next);
      expect(callbackValue.runtimeType, next.runtimeType);
      expect(builds, baseline, reason: '布局期通知应在帧尾派发，再由下一帧重建读者');
      await tester.pump();
      expect(value, restore ? 1 : next);
      expect(value.runtimeType, restore ? int : next.runtimeType);
      expect(builds, baseline + (restore ? 0 : 1));

      if (restore) {
        _setVars(source, a: 3);
        await tester.pump();
        expect(value, 3, reason: '取消延期通知不能清掉仍有效的构建依赖');
        expect(builds, baseline + 1);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('重新收集后的读者换父时释放旧源并订阅新源', (tester) async {
    final leftKey = GlobalKey();
    final rightKey = GlobalKey();
    final readerKey = GlobalKey();
    var builds = 0;
    int? value;
    final reader = Builder(
      key: readerKey,
      builder: (context) {
        builds++;
        final style = ElView.of(context);
        style.getVar<int>('a');
        value = style.getVar<int>('b');
        return ElText('$value');
      },
    );
    Widget tree(bool left) => Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          for (final side in [true, false])
            Expanded(
              child: ElView(
                key: side ? leftKey : rightKey,
                style: ElStyle(vars: {'a': side ? 1 : 10, 'b': side ? 1 : 10}),
                child: side == left ? reader : const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );

    await tester.pumpWidget(tree(true));
    final left = tester.renderObject<ElRenderView>(find.byKey(leftKey));
    _setVars(left, a: 2);
    await tester.pump();
    await tester.pumpWidget(tree(false));
    final right = tester.renderObject<ElRenderView>(find.byKey(rightKey));
    expect(value, 10);
    final afterMove = builds;

    _setVars(left, a: 3, b: 3);
    await tester.pump();
    expect(builds, afterMove);

    _setVars(right, a: 10, b: 11);
    await tester.pump();
    expect(value, 11);
    expect(builds, afterMove + 1);
    expect(tester.takeException(), isNull);
  });
}
