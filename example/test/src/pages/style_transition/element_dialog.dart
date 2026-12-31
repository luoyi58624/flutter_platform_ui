part of 'index_test.dart';

void _elementDialogTests() {
  final panel = find.byKey(const .new('floating-panel'));

  testWidgets('提示框显示关闭确认文案，取消和确定并排靠右', (tester) async {
    await tester.openDemo();
    await tester.tap(tester.label('Element 弹窗'));
    await tester.pumpAndSettle();

    final bounds = tester.getRect(panel);
    final cancel = tester.getRect(tester.label('取消'));
    final confirm = tester.getRect(tester.label('确定'));
    expect(bounds.width, 450);
    expect(tester.getTopLeft(tester.label('提示')), bounds.topLeft + const .new(16, 16));
    expect(tester.label('你确定要关闭吗？'), findsOneWidget);
    expect(cancel.size, const Size(72, 40));
    expect(confirm.size, cancel.size);
    expect(cancel.topRight, confirm.topLeft - const .new(8, 0));
    expect(confirm.bottomRight, bounds.bottomRight - const .new(16, 16));
  });

  for (final dismiss in ['取消', '确定', '遮罩', '系统返回']) {
    testWidgets('$dismiss关闭：透明度线性变化，位移与遮罩沿原曲线倒放', (tester) async {
      await tester.openDemo();
      await tester.tap(tester.label('Element 弹窗'));
      await tester.pump();

      final node = DivElement.from(tester.renderObject(panel))!;
      final scrim = Div.of(node).element;
      final title = tester.label('提示');
      final start = tester.getTopLeft(title).dy;
      const Color black54 = .new(0x8a000000);

      // 以旧版控制器进度为基准，直接核对实际位移与两层透明度。
      void expectFrame(double progress) {
        expect(node.currentStyle.box.opacity, closeTo(progress, .001));
        expect(tester.getTopLeft(title).dy - start, closeTo(24 * Curves.easeOut.transform(progress), .01));
        expect(scrim.currentStyle.box.bgColor!.a, closeTo(black54.a * Curves.decelerate.transform(progress), .001));
      }

      expectFrame(0);
      if (dismiss == '系统返回') {
        // 只进入了 100ms，退场也只应耗时 100ms。
        await tester.pump(const .new(milliseconds: 100));
        expectFrame(.4);
        await tester.binding.handlePopRoute();
        await tester.pump();
        expectFrame(.4);
        await tester.pump(const .new(milliseconds: 50));
        expectFrame(.2);
        await tester.pump(const .new(milliseconds: 50));
      } else {
        await tester.pump(const .new(milliseconds: 125));
        expectFrame(.5);
        await tester.pump(const .new(milliseconds: 125));
        expectFrame(1);
        expect(scrim.currentStyle.box.bgColor, black54);
        if (dismiss == '遮罩') {
          await tester.tapAt(const .new(12, 12));
        } else {
          await tester.tap(tester.label(dismiss));
        }
        await tester.pump();
        await tester.pump(const .new(milliseconds: 125));
        expectFrame(.5);
        await tester.pump(const .new(milliseconds: 125));
      }

      await tester.pump();
      expect(panel, findsNothing);
      expect(tester.label('打开弹窗').hitTestable(), findsOneWidget);
    });
  }
}
