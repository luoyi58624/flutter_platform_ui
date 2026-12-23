import 'package:base_ui/base_ui.dart';
import 'package:example/main.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const message = '本周六在东湖绿道北门集合。出发时间由 08:00 调整为 08:30，请提前十分钟到达。';
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final notice = find.byKey(const ValueKey('ride-notice'));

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
    // 让整段进入视口，不能只滚到窄屏上换行后的链接。
    await tester.ensureVisible(route);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(route) + const Offset(8, 12));
    await tester.pumpAndSettle();
    expect(link, findsOneWidget);
    await tester.tap(link);
    await tester.pumpAndSettle();
    final stops = label('北门 → 湖心亭 → 杉林驿站 → 北门');
    expect(stops, findsOneWidget);

    tester.view.physicalSize = const Size(960, 640);
    await tester.pumpAndSettle();
    expect(stops, findsOneWidget);
    await tester.ensureVisible(label('收起路线'));
    await tester.tap(label('收起路线'));
    await tester.pumpAndSettle();
    expect(stops, findsNothing);
    expect(link, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));

  testWidgets('全选覆盖离屏段落、行内组件和当前展开的路线，不含标题栏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await open(tester);
    final selection = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    Future<String> selectAll() async {
      await tester.tap(label('全选'));
      await tester.pumpAndSettle();
      final text = selection.text!;
      expect(label('已选 ${text.characters.length} 字'), findsOneWidget);
      return text;
    }

    final collapsed = await selectAll();
    expect(collapsed, startsWith('周末骑行  /  东湖环线'));
    expect(collapsed, contains(message));
    expect(collapsed, contains(RegExp(r'本期共 24 个名额，还剩 6 个。\s*报名中')));
    expect(collapsed, contains('¥68.00 / 人'));
    expect(collapsed, contains('查看路线'));
    expect(collapsed, isNot(contains('归还租借的单车')));
    expect(collapsed, endsWith('周六见，别忘了带上相机。'));
    expect(collapsed, isNot(contains('\uFFFC')));
    selection.clear();
    await tester.pumpAndSettle();
    await tester.ensureVisible(label('查看路线'));
    await tester.tap(label('查看路线'));
    await tester.pumpAndSettle();
    final expanded = await selectAll();
    expect(expanded, contains('收起路线\n北门 → 湖心亭 → 杉林驿站 → 北门'));
    expect(expanded, contains('11:00  北门  18 km\n归还租借的单车'));
    expect(expanded, isNot(contains('查看路线')));
    expect(expanded, endsWith('周六见，别忘了带上相机。'));
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));

  testWidgets('跨行和跨段拖选复制嵌套文字，整篇复制与全选结果一致', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(960, 2200);
    addTearDown(tester.view.reset);
    await open(tester);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    Future<String?> dragCopy(Finder first, Finder last) async {
      copied = null;
      final start = tester.getTopLeft(first) + const Offset(1, 12);
      final end = tester.getBottomRight(last) - const Offset(1, 12);
      final drag = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
      await drag.moveTo(end);
      await drag.up();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      return copied;
    }

    expect(await dragCopy(notice, notice), message);
    final paragraphs = find.descendant(of: find.byType(DocsSelection), matching: find.byType(Text));
    final article = await dragCopy(paragraphs.first, paragraphs.last);
    await tester.tap(label('全选'));
    await tester.pumpAndSettle();
    final selection = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    expect(article, contains(message));
    expect(article, selection.text);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
