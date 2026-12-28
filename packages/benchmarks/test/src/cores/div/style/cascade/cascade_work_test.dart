import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../support/core.dart' show BenchmarkProbe, DivElementTestAccess, ElTestApp, TestFrame;

enum _VariableKey { primary }

void main() {
  group('挂载级联', () {
    List<RenderDiv> allRenderDivs(WidgetTester tester) => tester.renderObjectList<RenderDiv>(find.byType(Div)).toList();

    Widget wrap(Widget child) => MediaQuery(
      data: const MediaQueryData(size: Size(1000, 800)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: TestFrame(alignment: Alignment.topLeft, child: child),
      ),
    );

    testWidgets('探针：EmptyDiv-100 首挂每个节点只级联一次', (tester) async {
      tester.view.physicalSize = const Size(720, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Widget build() => Div(
        style: .new(width: 360, height: 800),
        child: List<Widget>.generate(100, (_) => const Div(), growable: false),
      );

      BenchmarkProbe.reset();
      await tester.pumpWidget(wrap(build()));
      final snap = BenchmarkProbe.snapshot();
      expect(snap['cascadeTickCount'], 101);
      // 父节点直接生成尺寸快照，子级共享默认继承值，整棵树都不需要构建器。
      expect(snap['builderBuildCount'], 0);
      final nodes = allRenderDivs(tester);
      expect(nodes, hasLength(101));
      expect(nodes.skip(1).map((n) => n.committedResolvedStyle), everyElement(same(ResolvedStyle.initial)));
    });

    testWidgets('mount：继承暗色与窗口断点的 100 个子节点各级联一次', (tester) async {
      tester.view.physicalSize = Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Widget tree() => ThemeModeProvider(
        data: ThemeModeData(brightness: .dark),
        child: Div(
          style: Style(vars: {_VariableKey.primary: Color(0xFF2196F3)}),
          child: List<Widget>.generate(
            100,
            (_) => Div(
              style: Style(
                bgColor: Color(0xFFFFFFFF),
                md: Style(fontSize: 17),
                lg: Style(fontWeight: .w600),
                onDark: Style(
                  vars: {_VariableKey.primary: Color(0xFFFF9800)},
                  md: Style(bgColor: Color(0xFF3F51B5)),
                ),
              ),
            ),
            growable: false,
          ),
        ),
      );

      BenchmarkProbe.reset();
      await tester.pumpWidget(wrap(tree()));
      expect(BenchmarkProbe.cascadeTickCount, 101);
      final children = allRenderDivs(tester).skip(1).map((renderDiv) => renderDiv.committedResolvedStyle);
      expect(children.length, 100);
      for (final child in children) {
        expect(child.box.bgColor, Color(0xFF3F51B5));
        expect(child.textStyle.fontSize, 17);
        expect(child.textStyle.fontWeight, FontWeight.w600);
        expect(child.vars[_VariableKey.primary], Color(0xFFFF9800));
      }
    });
  });

  group('深链传播开销', () {
    Widget chain(int depth, Key rootKey) {
      Widget child = const Div(child: 'leaf text');
      for (var i = 0; i < depth; i++) {
        child = Div(
          style: const Style(padding: .all(0.5)),
          child: child,
        );
      }
      return ElTestApp(
        home: TestFrame(
          alignment: Alignment.topLeft,
          child: Div(
            key: rootKey,
            style: const Style(
              color: Color(0xff222222),
              onDark: Style(color: Color(0xffeeeeee)),
            ),
            child: child,
          ),
        ),
      );
    }

    Future<int> workForDepth(WidgetTester tester, int depth) async {
      final rootKey = ValueKey<int>(depth);
      await tester.pumpWidget(chain(depth, rootKey));
      await tester.pump();

      BenchmarkProbe.reset();
      tester.element<DivElement>(find.byKey(rootKey)).setDarkForTest(true);
      await tester.pump();
      final s = BenchmarkProbe.snapshot();
      final work = (s['cascadeTickCount'] ?? 0) + (s['builderBuildCount'] ?? 0);
      debugPrint(
        'depth=$depth work=$work '
        '(tick=${s['cascadeTickCount']} build=${s['builderBuildCount']} propagate=${s['propagateCount']})',
      );
      return work;
    }

    testWidgets('dark 翻转传播成本随深度线性，禁止指数', (tester) async {
      final w12 = await workForDepth(tester, 12);
      final w24 = await workForDepth(tester, 24);

      // 线性合约：深度 ×2 → 工作量 ≤ ×3 + 常数余量（借用/补链的头部开销）。
      // 指数回归下 w24 ≈ 4096 × w12，一触即挂。
      expect(w24, lessThanOrEqualTo(w12 * 3 + 64), reason: '继承传播工作量随深度超线性增长——双走指数回归？');
      // 绝对数量级兜底：24 层链一次翻转的总工作量应在百级，不允许上万。
      expect(w24, lessThan(10000), reason: '24 层链单次 dark 翻转工作量数量级异常');
    });
  });
}
