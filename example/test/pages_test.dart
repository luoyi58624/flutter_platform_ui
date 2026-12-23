import 'package:base_ui/base_ui.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/selection.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerScrollEvent, kSecondaryMouseButton;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const virtualHint = '全选只会选中当前可见的段落。继续滚动时，新出现的段落也会被选中。';
  Finder label(String text) => find.byWidgetPredicate((w) => w is ElView && w.child == text);

  Future<void> open(WidgetTester tester, String name) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(label(name));
    await tester.pumpAndSettle();
  }

  testWidgets('首页进入按钮示例，操作计数器后可返回首页', (tester) async {
    await open(tester, '按钮');
    expect(tester.widget<Button>(label('减一')).disabled, isTrue);
    await tester.tap(label('加一'));
    await tester.pump();
    expect(label('1'), findsOneWidget);
    await tester.tap(label('减一'));
    await tester.pump();
    expect(label('0'), findsOneWidget);
    await tester.tap(label('加一'));
    await tester.pump();
    await tester.tap(label('重置'));
    await tester.pump();
    expect(label('0'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  });

  testWidgets('菜单页仅在触发后显示菜单，选择子菜单项后关闭', (tester) async {
    await open(tester, '右键菜单');
    const point = Offset(120, 110);
    await tester.tapAt(point, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.byType(ElMenu), findsNothing);
    await tester.tapAt(point, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.byType(ElMenu), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(label('打开方式')));
    await tester.pump(tester.widget<ElMenu>(find.byType(ElMenu)).hoverIntent.openDelay);
    await tester.pumpAndSettle();
    expect(label('Visual Studio Code'), findsOneWidget);
    await tester.tap(label('Sketch'));
    await tester.pumpAndSettle();
    expect(find.byType(ElMenu), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('跨段拖选同步字数，全文选择包含离屏段落但不包含导航栏', (tester) async {
    final article = await tester.runAsync(SelectionPage.loadArticle);
    await open(tester, '长文本选中');
    expect(label(virtualHint), findsNothing);
    final controller = tester.widget<ElDocsSelection>(find.byType(ElDocsSelection)).controller!;
    final paragraphs = find.descendant(of: find.byType(ElDocsSelection), matching: find.byType(ElText));
    expect(tester.getSize(find.byType(ElScroll)).width, 800);
    expect(tester.getRect(paragraphs.first).center.dx, 400);
    final drag = await tester.startGesture(
      tester.getTopLeft(paragraphs.first) + const Offset(2, 12),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(tester.getCenter(paragraphs.at(1)));
    await drag.up();
    await tester.pumpAndSettle();
    final selected = controller.text!;
    expect(selected, contains('六点四十'));
    expect(selected, contains('我买的是'));
    expect(label('已选 ${selected.characters.length} 个字符'), findsOneWidget);
    controller.selectAll();
    await tester.pumpAndSettle();
    final text = controller.text!;
    expect(text, article!.join('\n'));
    expect(label('已选 100000 个字符'), findsOneWidget);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await controller.copy();
    expect(copied, text);
    final top = tester.getTopLeft(paragraphs.first).dy;
    await tester.sendEventToBinding(const PointerScrollEvent(position: Offset(8, 320), scrollDelta: Offset(0, 220)));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(paragraphs.first).dy, lessThan(top));
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('虚拟列表按需构建，全选随滚动扩展并保留离屏段落', (tester) async {
    await tester.runAsync(SelectionPage.loadArticle);
    await open(tester, '虚拟滚动 - 文本选中');
    expect(label(virtualHint), findsOneWidget);
    final controller = tester.widget<ElDocsSelection>(find.byType(ElDocsSelection)).controller!;
    expect(find.byType(ElText).evaluate().length, lessThan(20));
    controller.selectAll();
    await tester.pumpAndSettle();
    final initial = controller.text!;
    expect(initial, isNot(contains(virtualHint)));
    expect(initial, contains('早上六点四十'));
    expect(initial.length, lessThan(100000));
    await tester.sendEventToBinding(const PointerScrollEvent(position: Offset(790, 320), scrollDelta: Offset(0, 460)));
    await tester.pumpAndSettle();
    expect(controller.text, startsWith(initial));
    expect(controller.text!.length, greaterThan(initial.length));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
