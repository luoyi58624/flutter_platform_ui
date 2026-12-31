part of 'index_test.dart';

void _floatingPanelTests() {
  final panel = find.byKey(const .new('floating-panel'));
  for (final (host, show, close) in [('OverlayEntry', '插入色块', '点击移除'), ('showGeneralDialog', '打开弹窗', '关闭弹窗')]) {
    testWidgets('$host 用 starting 从上方淡入，点击后原地淡出再移除', (tester) async {
      await tester.openDemo();
      await tester.tap(tester.label(show));
      await tester.pump();
      final node = DivElement.from(tester.renderObject(panel))!;
      double opacity() => node.currentStyle.box.opacity!;
      double top() => tester.getTopLeft(tester.label(close)).dy;
      final start = top();
      expect(opacity(), 0);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 120));
      expect(opacity(), inExclusiveRange(0, 1));
      expect(top(), inExclusiveRange(start, start + 36));
      await tester.pumpAndSettle();
      expect(opacity(), 1);
      expect(top(), closeTo(start + 36, .001));

      await tester.tap(tester.label(close));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 120));
      expect(panel, findsOneWidget);
      expect(opacity(), inExclusiveRange(0, 1));
      expect(top(), closeTo(start + 36, .001));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.label('插入色块').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('OverlayEntry 入场中点击立即停止移动，重新插入后离开页面不残留', (tester) async {
    await tester.openDemo();
    await tester.tap(tester.label('插入色块'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 90));
    final node = DivElement.from(tester.renderObject(panel))!;
    final frame = node.currentStyle.box;
    expect(frame.opacity, inExclusiveRange(0, 1));
    await tester.tap(tester.label('点击移除'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    expect(node.currentStyle.box.transform, frame.transform);
    expect(node.currentStyle.box.opacity, inExclusiveRange(0, frame.opacity!));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);

    await tester.tap(tester.label('插入色块'));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await tester.tap(find.byKey(const .new('back')));
    await tester.pumpAndSettle();
    expect(tester.label('Base UI'), findsOneWidget);
    expect(panel, findsNothing);
  });

  testWidgets('showGeneralDialog 遮罩与面板同步渐变，点击遮罩或中途返回都不会提前变亮', (tester) async {
    await tester.openDemo();
    for (final barrier in [true, false]) {
      await tester.tap(tester.label('打开弹窗'));
      await tester.pump();
      final node = DivElement.from(tester.renderObject(panel))!;
      final scrim = Div.of(node).element;
      final fullAlpha = scrim.targetStyle.box.bgColor!.a;
      double alpha() => scrim.currentStyle.box.bgColor!.a;

      void expectInSync() {
        final opacity = node.currentStyle.box.opacity!;
        expect(opacity, inExclusiveRange(0, 1));
        expect(alpha() / fullAlpha, closeTo(opacity, .01), reason: '遮罩剩余深度应与面板不透明度一致');
      }

      expect(alpha(), 0);
      await tester.pump(const .new(milliseconds: 100));
      expectInSync();
      if (barrier) {
        await tester.pumpAndSettle();
        expect(alpha(), fullAlpha);
        await tester.tapAt(const .new(12, 12));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const .new(milliseconds: 60));
        expectInSync();
      }
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.label('打开弹窗').hitTestable(), findsOneWidget);
    }
  });
}
