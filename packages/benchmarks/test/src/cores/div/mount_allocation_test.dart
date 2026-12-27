import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/core.dart' show BenchmarkProbe, TestBox, TestFrame;

void main() {
  group('挂载分配', () {
    const n = 100;

    Widget wrap(Widget child) => MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: TestFrame(alignment: Alignment.topLeft, child: child),
      ),
    );

    Widget rows(Widget Function(int i) row) =>
        Column(mainAxisSize: MainAxisSize.min, children: <Widget>[for (var i = 0; i < n; i++) row(i)]);

    void enlargeViewport(WidgetTester tester) {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Future<Map<String, int>> mount(WidgetTester tester, Widget child) async {
      // 预热一轮：把 const canonical intern / 静态 memo 之类的一次性成本排除，
      // 只测稳态挂载的边际分配。
      await tester.pumpWidget(wrap(child));
      await tester.pumpWidget(wrap(const TestBox(width: 0, height: 0)));
      BenchmarkProbe.reset();
      await tester.pumpWidget(wrap(child));
      return BenchmarkProbe.snapshot();
    }

    void report(String label, Map<String, int> s) {
      const keys = <String>[
        'paintControllerInstantiateCount',
        'textLayerInstantiateCount',
        'intrinsicsCacheInstantiateCount',
        'stateSourceInstantiateCount',
        'animDriverInstantiateCount',
        'focusStateInstantiateCount',
        'forgottenChildrenAllocCount',
      ];
      final buf = StringBuffer('\n[$label] N=$n\n');
      for (final k in keys) {
        buf.writeln('  ${k.replaceAll('InstantiateCount', '').replaceAll('AllocCount', '').padRight(22)} ${s[k]}');
      }
      // ignore: avoid_print
      print(buf);
    }

    testWidgets('裸行 × N：所有协作体分配恒 0', (tester) async {
      enlargeViewport(tester);
      final s = await mount(tester, rows((_) => const Div()));
      report('裸行 Div()', s);

      expect(s['paintControllerInstantiateCount'], 0, reason: '无盒装饰不得建 PaintController');
      expect(s['textLayerInstantiateCount'], 0, reason: '无文本载荷不得建 TextEngine');
      expect(s['intrinsicsCacheInstantiateCount'], 0, reason: '无 intrinsic 上游不得建 IntrinsicsCache');
      expect(s['stateSourceInstantiateCount'], 0, reason: '无 listener/group 不得建 DivStateSource');
      expect(s['animDriverInstantiateCount'], 0, reason: '无 transitions 不得建 driver');
      expect(s['focusStateInstantiateCount'], 0, reason: '不可聚焦节点不得建焦点状态');
      expect(s['forgottenChildrenAllocCount'], 0, reason: '非多子路径不得建 _forgottenChildren');
    });

    testWidgets('纯文本行 × N：只建 TextEngine', (tester) async {
      enlargeViewport(tester);
      final s = await mount(tester, rows((i) => Div(child: 'row $i')));
      report('纯文本行', s);

      expect(s['textLayerInstantiateCount'], n, reason: '每个文本节点恰一个 painter');
      expect(s['paintControllerInstantiateCount'], 0);
      expect(s['intrinsicsCacheInstantiateCount'], 0);
      expect(s['stateSourceInstantiateCount'], 0);
      expect(s['animDriverInstantiateCount'], 0);
      expect(s['focusStateInstantiateCount'], 0);
      expect(s['forgottenChildrenAllocCount'], 0);
    });

    testWidgets('矩形纯色行不分配绘制控制器', (tester) async {
      enlargeViewport(tester);
      final s = await mount(
        tester,
        rows((_) => const Div(style: .new(width: 100, height: 8, bgColor: .new(0xff112233)))),
      );
      report('bgColor 行', s);

      expect(s['paintControllerInstantiateCount'], 0);
      expect(s['textLayerInstantiateCount'], 0);
      expect(s['intrinsicsCacheInstantiateCount'], 0);
      expect(s['animDriverInstantiateCount'], 0);
      expect(s['focusStateInstantiateCount'], 0);
      expect(s['forgottenChildrenAllocCount'], 0);
    });

    testWidgets('圆角加底色仍按实际需要分配控制器', (tester) async {
      enlargeViewport(tester);
      final s = await mount(
        tester,
        rows(
          (_) => const Div(
            style: .new(width: 100, height: 8, bgColor: .new(0xff112233), borderRadius: .all(.circular(2))),
          ),
        ),
      );
      expect(s['paintControllerInstantiateCount'], n);
      expect(s['eventDispatcherInstantiateCount'], 0);
    });

    testWidgets('挂载 / 卸载往返 × 3：计数线性，无跨轮残留', (tester) async {
      enlargeViewport(tester);
      final child = rows((i) => Div(child: 'row $i'));
      await tester.pumpWidget(wrap(child));
      await tester.pumpWidget(wrap(const TestBox(width: 0, height: 0)));

      BenchmarkProbe.reset();
      for (var round = 0; round < 3; round++) {
        await tester.pumpWidget(wrap(child));
        await tester.pumpWidget(wrap(const TestBox(width: 0, height: 0)));
      }
      final s = BenchmarkProbe.snapshot();
      report('往返 ×3（文本行）', s);

      // 每轮重新挂载 = 重新建 painter，3 轮 3N；超出说明同一轮内重复 ensure。
      expect(s['textLayerInstantiateCount'], 3 * n);
      expect(s['paintControllerInstantiateCount'], 0);
      expect(s['focusStateInstantiateCount'], 0);
      expect(s['forgottenChildrenAllocCount'], 0);
    });
  });

  group('空视图与对象复用', () {
    Widget shell(Widget child) {
      return MediaQuery(
        data: MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: TestBox(constraints: BoxConstraints(maxWidth: 800, maxHeight: 600), child: child),
          ),
        ),
      );
    }

    group('T28 — EmptyDiv 零税基线', () {
      testWidgets('EmptyDiv × 10：5 计数器全 0', (tester) async {
        BenchmarkProbe.reset();
        await tester.pumpWidget(shell(Wrap(children: List<Widget>.generate(10, (i) => Div()))));
        final snap = BenchmarkProbe.snapshot();
        expect(snap['stateSourceInstantiateCount'], 0, reason: '空 Div 不应触发 stateSource alloc');
        expect(snap['animDriverInstantiateCount'], 0, reason: '空 Div 无 transitions 不应触发 driver alloc');
        expect(snap['textLayerInstantiateCount'], 0, reason: '空 Div 无文本内容不应触发 TextEngine alloc');
        expect(snap['textLayerInstantiateCount'], 0, reason: '空 Div 无文本载荷不应触发 textLayer alloc');
        expect(
          snap['intrinsicsCacheInstantiateCount'],
          0,
          reason: '空 Div 无 IntrinsicWidth 上游包裹不应触发 intrinsicsCache alloc',
        );
      });

      testWidgets('SizedBox 静态 style 无变体：5 计数器全 0', (tester) async {
        BenchmarkProbe.reset();
        await tester.pumpWidget(
          shell(
            Wrap(
              children: List<Widget>.generate(
                10,
                (i) => Div(style: .new(width: 20, height: 20, bgColor: Color(0xff00ff00))),
              ),
            ),
          ),
        );
        final snap = BenchmarkProbe.snapshot();
        expect(snap['stateSourceInstantiateCount'], 0);
        expect(snap['animDriverInstantiateCount'], 0);
        expect(snap['textLayerInstantiateCount'], 0);
        expect(snap['textLayerInstantiateCount'], 0);
        expect(snap['intrinsicsCacheInstantiateCount'], 0);
      });

      testWidgets('Column 多子（Flutter 布局）：5 计数器全 0', (tester) async {
        BenchmarkProbe.reset();
        await tester.pumpWidget(
          shell(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(
                5,
                (i) => Div(style: .new(width: 30, height: 30, bgColor: Color(0xff0000ff))),
              ),
            ),
          ),
        );
        final snap = BenchmarkProbe.snapshot();
        expect(snap['stateSourceInstantiateCount'], 0, reason: '无变体 Div 子：不应有 stateSource');
        expect(snap['animDriverInstantiateCount'], 0);
        expect(snap['textLayerInstantiateCount'], 0);
        expect(snap['textLayerInstantiateCount'], 0);
        expect(snap['intrinsicsCacheInstantiateCount'], 0);
      });

      testWidgets('widget 子 Div：textLayer 不 alloc', (tester) async {
        BenchmarkProbe.reset();
        await tester.pumpWidget(
          shell(
            Div(
              style: .new(width: 100, height: 100, bgColor: Color(0xffcccccc)),
              child: TestBox(width: 50, height: 50),
            ),
          ),
        );
        final snap = BenchmarkProbe.snapshot();
        expect(snap['textLayerInstantiateCount'], 0, reason: 'widget 子不是文本载荷，不应触发 textLayer alloc');
        expect(snap['textLayerInstantiateCount'], 0);
      });
    });
  });
}
