part of 'index_test.dart';

void _messageTests() {
  testWidgets('只有设置 starting 的新消息上移淡入，标为已读不重播入场', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await tester.openDemo();
    await tester.tap(tester.label('接收新消息'));
    await tester.pump();

    final notices = find.byKey(const ValueKey(1));
    expect(notices, findsNWidgets(2));
    final plain = tester.renderObject<RenderDiv>(notices.first);
    final animated = tester.renderObject<RenderDiv>(notices.last);
    double? opacity() => animated.committedResolvedStyle.box.opacity;
    double offsetY() => animated.committedResolvedStyle.box.transform!.toMatrix4().getTranslation().y;
    expect(plain.committedResolvedStyle.box.opacity, 1);
    expect(opacity(), 0);
    expect(offsetY(), 20);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    expect(opacity(), inExclusiveRange(0, 1));
    expect(offsetY(), inExclusiveRange(0, 20));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(offsetY(), 0);

    final unreadColor = animated.committedResolvedStyle.box.bgColor;
    await tester.tap(tester.label('标为已读'));
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(notices.last), same(animated));
    expect(opacity(), 1);
    expect(offsetY(), 0);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    final changingColor = animated.committedResolvedStyle.box.bgColor;
    await tester.pumpAndSettle();
    expect(tester.label('已读'), findsNWidgets(2));
    final readColor = animated.committedResolvedStyle.box.bgColor;
    expect(readColor, isNot(unreadColor));
    expect(changingColor, isNot(anyOf(unreadColor, readColor)));
  });
}
