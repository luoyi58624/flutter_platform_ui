import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart' show ScrollScope, Div, M2Dialog, M2Tooltip;

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  final share = find.byKey(const Key('share-file'));
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final tip = label('开启共享后团队成员可通过链接查看');
  final closeTip = label('关闭共享后已有链接将失效');

  testWidgets('共享说明可悬停预览，单击后切换到持久阅读，Esc 返回示例', (tester) async {
    await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('tooltip'), initialRtl: true),
      const Size(320, 540),
      scale: 1.5,
    );
    final action = find.byKey(const Key('link-permissions'));
    await ScrollScope.reveal(tester.element(action));
    await tester.pumpAndSettle();
    final preview = tester.widget<M2Tooltip>(find.ancestor(of: action, matching: find.byType(M2Tooltip)));
    final text = label(preview.message as String);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(action));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(text, findsOneWidget);
    await tester.tap(action);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(find.byType(M2Dialog), findsOneWidget);
    expect(text, findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(text, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(M2Dialog), findsNothing);
    expect(action, findsOneWidget);
    expect(text, findsNothing);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('RTL 大字：长按只展示说明，鼠标接力拖出释放，点击才改变共享范围', (tester) async {
    final root = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('tooltip'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    await tester.longPress(share);
    await tester.pumpAndSettle();
    expect(label('仅自己可见'), findsOneWidget);
    expect(tester.getRect(tip).right, lessThan(tester.getRect(share).left));
    await Evidence.save(tester, root, 'm2-tooltip-share-large');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final panel = tester.getCenter(tip);
    await mouse.moveTo(panel);
    await tester.pump(const Duration(seconds: 4));
    expect(tip, findsOneWidget);
    await mouse.down(panel);
    await mouse.moveTo(Offset.zero);
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(tip, findsNothing);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(label('团队可查看'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(share));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(closeTip, findsOneWidget);
    await tester.tap(find.byKey(const Key('back')));
    await tester.pumpAndSettle();
    expect(closeTip, findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(.windows));
}
