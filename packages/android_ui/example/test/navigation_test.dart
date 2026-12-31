import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show PageView;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart'
    show AndroidBottomTabBar, AndroidIconButton, AndroidListTile, Scroll, ScrollState;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  testWidgets('同一个导航栏从 M2 切到 M3，保留收藏页和收藏记录', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('navigation')),
      const .new(390, 844),
    );
    final bar = find.byType(AndroidBottomTabBar);
    expect(tester.getSize(bar).height, 56);
    await tester.tapAt(tester.getCenter(bar), kind: .mouse);
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidBottomTabBar>(bar).selectedIndex, 1);
    expect(tester.widget<AndroidListTile>(find.byType(AndroidListTile)).title, '暂无收藏');
    await tester.tap(find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '收藏节目'));
    await tester.pumpAndSettle();
    await Evidence.save(tester, key, 'm2-navigation');
    await tester.tap(find.byKey(const Key('version')));
    await tester.pumpAndSettle();
    expect(tester.getSize(bar).height, 80);
    expect(tester.widget<AndroidBottomTabBar>(bar).selectedIndex, 1);
    expect(tester.widget<AndroidListTile>(find.byType(AndroidListTile)).title, '漫步湖畔');
    await Evidence.save(tester, key, 'm3-navigation');
    await tester.drag(find.byType(PageView), const .new(-260, 0), kind: .mouse);
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidBottomTabBar>(bar).selectedIndex, 1);
    await tester.drag(find.byType(PageView), const .new(-260, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidBottomTabBar>(bar).selectedIndex, 2);
    expect(tester.widget<AndroidListTile>(find.byType(AndroidListTile)).title, '清晨的街道');
    await tester.drag(find.byType(PageView), const .new(260, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidBottomTabBar>(bar).selectedIndex, 1);
    expect(tester.widget<AndroidListTile>(find.byType(AndroidListTile)).title, '漫步湖畔');
  });

  testWidgets('直接打开靠后示例可见选中项，手动上翻不被换肤打断，返回总览时重新定位', (tester) async {
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('tree')), const Size(1100, 640));
    final tree = find.byKey(const Key('nav-tree'));
    final home = find.byKey(const Key('nav-home'));
    expect(tree.hitTestable(), findsOneWidget);
    final list = find.byKey(const Key('gallery-navigation'));
    final controller = tester.state<ScrollState>(find.descendant(of: list, matching: find.byType(Scroll)).first);
    controller.jumpTo(0);
    await tester.pump();
    expect(home.hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(const Key('theme')));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    controller.jumpTo(controller.maxScrollExtent);
    await tester.pump();
    await tester.tap(find.byKey(const Key('back')));
    await tester.pump();
    await tester.pump();
    expect(home.hitTestable(), findsOneWidget);
  });

  testWidgets('桌面与抽屉跨断点：手动滚动和搜索条件不丢，仍能打开筛选项', (tester) async {
    const desktop = Size(1100, 640);
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('switch')), desktop);
    final input = find.byKey(const Key('search'));
    final table = find.byKey(const Key('nav-table'));
    // 新增示例会改变表格距底部的行数，滚到底应检查最后一个入口。
    final last = find.byKey(ValueKey('nav-${Exhibit.all.last.id}'));
    final list = find.byKey(const Key('gallery-navigation'));
    final controller = tester.state<ScrollState>(find.descendant(of: list, matching: find.byType(Scroll)).first);
    controller.jumpTo(controller.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    final offset = controller.offset;

    Future<void> roundTrip() async {
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect(input, findsNothing);
      tester.view.physicalSize = desktop;
      await tester.pumpAndSettle();
    }

    await roundTrip();
    expect(tester.state<ScrollState>(find.descendant(of: list, matching: find.byType(Scroll)).first).offset, offset);
    expect(last.hitTestable(), findsOneWidget);
    await tester.tap(input);
    await tester.pump();
    tester.testTextInput.enterText('table');
    await tester.pumpAndSettle();
    await roundTrip();
    expect(find.byKey(const Key('nav-input')), findsNothing);
    expect(table.hitTestable(), findsOneWidget);
    await tester.tap(table);
    await tester.pumpAndSettle();
    expect(find.byWidget(Exhibit.named('table').page), findsOneWidget);
  });

  testWidgets('RTL 抽屉大字下仍可定位当前项；搜索、清空后找回原入口', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('feedback'), initialDark: true, initialRtl: true),
      const Size(390, 744),
      scale: 1.5,
    );
    await tester.tap(find.byKey(const Key('catalog')));
    await tester.pumpAndSettle();
    final selected = find.byKey(const Key('nav-feedback'));
    expect(selected.hitTestable(), findsOneWidget);
    await Evidence.save(tester, key, 'm2-directory-rtl');
    await tester.tap(find.byKey(const Key('search')));
    await tester.pump();
    tester.testTextInput.enterText('AndroidTable');
    await tester.pump();
    expect(find.byKey(const Key('nav-table')).hitTestable(), findsOneWidget);
    tester.testTextInput.enterText('');
    await tester.pump();
    await tester.pump();
    expect(selected.hitTestable(), findsOneWidget);
  });

  testWidgets('搜索回车仅打开唯一或精确结果，候选组字期间不抢走回车', (tester) async {
    await Evidence.mount(tester, const GalleryApp(), const Size(1100, 640));
    final search = find.byKey(const Key('search'));
    for (final query in ['菜单', 'missing', '  ']) {
      await tester.tap(search);
      await tester.pump();
      tester.testTextInput.enterText(query);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('back')), findsNothing);
    }
    await tester.tap(search);
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'tree',
        selection: TextSelection.collapsed(offset: 4),
        composing: TextRange(start: 0, end: 4),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.byKey(const Key('back')), findsNothing);
    // AndroidInput 与 AndroidInputNumber 同时匹配，前者精确命中。提交前故意不重建候选列表。
    tester.testTextInput.enterText(' AndroidINPUT ');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byWidget(Exhibit.named('input').page), findsOneWidget);
  });

  testWidgets('RTL 抽屉内用软键盘搜索打开唯一结果，同时关闭抽屉', (tester) async {
    await Evidence.mount(tester, const GalleryApp(initialRtl: true), const Size(360, 740), scale: 1.5);
    await tester.tap(find.byKey(const Key('catalog')));
    await tester.pumpAndSettle();
    final search = find.byKey(const Key('search'));
    await tester.tap(search);
    await tester.pump();
    tester.testTextInput.enterText('树');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(search, findsNothing);
    expect(find.byWidget(Exhibit.named('tree').page), findsOneWidget);
  });

  testWidgets('320 宽大字下标题用简写，日期控件使用画廊中文环境', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('date_picker'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    expect(GalleryFind.text('M2'), findsOneWidget);
    final context = tester.element(find.byKey(const Key('catalog')));
    expect(Localizations.localeOf(context).languageCode, 'zh');
    expect(Directionality.of(context), TextDirection.rtl);
    await Evidence.save(tester, key, 'm2-title-compact');
  });
}
