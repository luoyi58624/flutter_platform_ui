import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/rich_text.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const message = '本周六在东湖绿道北门集合。出发时间由 08:00 调整为 08:30，请提前十分钟到达。';
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final notice = find.byKey(const ValueKey('ride-notice'));

  // 单独装载十篇文章，保留真实的主题、导航和快捷键环境，不改变首页入口的篇数。
  Future<void> openLongDocument(WidgetTester tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    Navigator.of(tester.element(label('富文本')))
        .push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const RichTextPage(copies: 10)));
    await tester.pumpAndSettle();
  }

  testWidgets('首页默认打开单篇富文本，点击返回回到首页', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label('富文本')));
    await tester.tap(label('富文本'));
    await tester.pumpAndSettle();
    expect(notice, findsOneWidget);
    expect(tester.getSemantics(notice).label, message);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  });

  testWidgets('富文本示例保留完整段落，只有行内链接切换路线', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await openLongDocument(tester);
    expect(notice, findsNWidgets(10));
    expect(tester.getTopLeft(notice.last).dy, greaterThan(640));
    expect(tester.getSemantics(notice.first).label, message);
    expect(find.descendant(of: notice, matching: find.byType(Icon)), findsNWidgets(20));
    expect(label('报名中'), findsNWidgets(10));
    // 滚到第十篇，确保长文尾部的行内控件仍能命中。
    final link = label('查看路线').last;
    final route = find.ancestor(of: link, matching: find.byType(Text));
    // 让整段进入视口，不能只滚到窄屏上换行后的链接。
    await ScrollScope.reveal(tester.element(route));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(route) + const Offset(8, 12));
    await tester.pumpAndSettle();
    expect(label('查看路线'), findsNWidgets(10));
    await tester.tap(link);
    await tester.pumpAndSettle();
    final stops = label('北门 → 湖心亭 → 杉林驿站 → 北门');
    expect(stops, findsOneWidget);
    expect(label('查看路线'), findsNWidgets(9));

    tester.view.physicalSize = const Size(960, 640);
    await tester.pumpAndSettle();
    expect(stops, findsOneWidget);
    await ScrollScope.reveal(tester.element(label('收起路线')));
    await tester.tap(label('收起路线'));
    await tester.pumpAndSettle();
    expect(stops, findsNothing);
    expect(label('查看路线'), findsNWidgets(10));
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));

  testWidgets('行内勾选只更新所在文章的图标、字样和进度', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await openLongDocument(tester);
    Finder action(String name) => find.byWidgetPredicate((w) => w is Button && w.semanticLabel == name);
    final bars = find.byType(Progress);
    expect(bars, findsNWidgets(10));
    expect(action('勾选头盔'), findsNWidgets(10));
    await ScrollScope.reveal(tester.element(action('勾选头盔').first));
    await tester.pumpAndSettle();
    await tester.tap(action('勾选头盔').first);
    await tester.pumpAndSettle();
    expect(find.descendant(of: action('取消勾选头盔'), matching: find.byType(Icon)), findsOneWidget);
    expect(tester.widgetList<Progress>(bars).map((bar) => bar.value), [1, ...List.filled(9, 0)]);
    final selection = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    selection.selectAll();
    expect('随身装备  1/3'.allMatches(selection.text!), hasLength(1));
    expect('随身装备  0/3'.allMatches(selection.text!), hasLength(9));
    expect(selection.text, contains('头盔  水壶  外套'));
    selection.clear();
    await tester.pumpAndSettle();
    await tester.tap(action('取消勾选头盔'));
    await tester.pumpAndSettle();
    expect(action('勾选头盔'), findsNWidgets(10));
    expect(tester.widget<Progress>(bars.first).value, 0);
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));

  testWidgets('全选覆盖离屏段落、行内组件和当前展开的路线，不含标题栏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await openLongDocument(tester);
    final selection = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    Future<String> selectAll() async {
      await tester.tap(label('全选'));
      await tester.pumpAndSettle();
      final text = selection.text!;
      expect(label('已选 ${text.characters.length} 字'), findsOneWidget);
      return text;
    }

    final collapsed = await selectAll();
    expect(collapsed, startsWith('周末骑行  /  东湖环线  1/10'));
    expect(collapsed, contains('周末骑行  /  东湖环线  10/10'));
    expect(message.allMatches(collapsed), hasLength(10));
    expect(collapsed, contains(RegExp(r'本期共 24 个名额，还剩 6 个。\s*报名中')));
    expect(collapsed, contains('¥68.00 / 人'));
    expect(collapsed, contains('查看路线'));
    expect(collapsed, isNot(contains('归还租借的单车')));
    expect(collapsed, endsWith('周六见，别忘了带上相机。'));
    expect(collapsed, isNot(contains('\uFFFC')));
    selection.clear();
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label('查看路线').first));
    await tester.tap(label('查看路线').first);
    await tester.pumpAndSettle();
    final expanded = await selectAll();
    expect(expanded, contains('收起路线\n北门 → 湖心亭 → 杉林驿站 → 北门'));
    expect(expanded, contains('11:00  北门  18 km\n归还租借的单车'));
    expect('查看路线'.allMatches(expanded), hasLength(9));
    expect(expanded, endsWith('周六见，别忘了带上相机。'));
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));

  testWidgets('跨图标与组件拖选复制首篇，全选复制十篇且不含占位符', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(960, 2200);
    addTearDown(tester.view.reset);
    await openLongDocument(tester);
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

    expect(await dragCopy(notice.first, notice.first), message);
    final paragraphs = find.descendant(of: find.byType(DocsSelection), matching: find.byType(Text));
    final article = await dragCopy(paragraphs.first, label('周六见，别忘了带上相机。').first);
    await tester.tap(label('全选'));
    await tester.pumpAndSettle();
    final selection = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    expect(article, contains(message));
    expect(selection.text, startsWith('$article\n周末骑行  /  东湖环线  2/10'));
    await selection.copy();
    expect(copied, selection.text);
    expect(message.allMatches(copied!), hasLength(10));
    expect(copied, isNot(contains('\uFFFC')));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
