import 'package:base_ui/base_ui.dart';
import 'package:example/main.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const message = '本周六在东湖绿道北门集合。出发时间由 08:00 调整为 08:30，请提前十分钟到达。';
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final notice = find.descendant(of: find.byType(DocsSelection), matching: find.byType(Text));

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(label('富文本'));
    await tester.tap(label('富文本'));
    await tester.pumpAndSettle();
  }

  testWidgets('富文本示例保留完整段落，只有行内链接切换路线', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await open(tester);
    expect(notice, findsOneWidget);
    expect(tester.getSemantics(notice).label, message);
    expect(label('报名中'), findsOneWidget);
    final link = label('查看路线');
    final route = find.ancestor(of: link, matching: find.byType(Text));
    await tester.ensureVisible(link);
    await tester.tapAt(tester.getTopLeft(route) + const Offset(8, 12));
    await tester.pumpAndSettle();
    expect(link, findsOneWidget);
    await tester.tap(link);
    await tester.pumpAndSettle();
    final stops = find.bySemanticsLabel(RegExp('北门 → 湖心亭 → 杉林驿站 → 北门'));
    expect(stops, findsOneWidget);

    tester.view.physicalSize = const Size(960, 640);
    await tester.pumpAndSettle();
    expect(stops, findsOneWidget);
    await tester.tap(label('收起路线'));
    await tester.pumpAndSettle();
    expect(stops, findsNothing);
    expect(link, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));

  testWidgets('跨行拖选复制嵌套文字，保留原文和标点', (tester) async {
    await open(tester);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final bounds = tester.getRect(notice);
    final drag = await tester.startGesture(bounds.topLeft + const Offset(1, 12), kind: PointerDeviceKind.mouse);
    await drag.moveTo(bounds.bottomRight - const Offset(1, 12));
    await drag.up();
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(copied, message);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
