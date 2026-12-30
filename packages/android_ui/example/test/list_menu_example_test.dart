import 'package:flutter/services.dart' show SystemChannels;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart'
    show
        Div,
        Icons,
        AndroidListTile,
        AndroidMenu,
        AndroidPopupMenu,
        AndroidSelect,
        AndroidSwitch,
        Popup,
        PopupPlacement,
        Scroll;

import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  Finder tile(String title) => find.byWidgetPredicate((w) => w is AndroidListTile && w.title == title);
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> choose(WidgetTester t, String text) async {
    await t.tap(label(text));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('窄屏大字 RTL：切换行程不改变几何，详情行能打开确认框', (t) async {
    final key = await Evidence.mount(
      t,
      GalleryApp(initialPage: Exhibit.named('list_tile'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    final initial = t.getRect(tile('湖畔徒步'));
    expect(t.widget<AndroidListTile>(tile('湖畔徒步')).selected, isTrue);
    await Evidence.save(t, key, 'm2-list_tile-large');
    await choose(t, '北门集合');
    expect(t.widget<AndroidListTile>(tile('北门集合')).selected, isTrue);
    expect(t.widget<AndroidListTile>(tile('湖畔徒步')).selected, isFalse);
    expect(t.getRect(tile('湖畔徒步')), initial);
    await Scroll.reveal(t.element(tile('集合时间')));
    await t.pumpAndSettle();
    await choose(t, '集合时间');
    expect(label('周六 08:45 在北门集合'), findsOneWidget);
    await choose(t, '知道了');
    expect(label('周六 08:45 在北门集合'), findsNothing);
  });

  testWidgets('桌面：复制、收藏和排序作用于当前文件，重排不改变选择', (t) async {
    final key = await Evidence.mount(t, GalleryApp(initialPage: Exhibit.named('menu')), const Size(1240, 800));
    final clipboard = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard.add(call.arguments['text'] as String);
      return null;
    });
    await choose(t, '项目排期');
    await choose(t, '复制名称');
    expect(clipboard, ['项目排期']);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await choose(t, '收藏');
    expect(t.widget<AndroidListTile>(tile('项目排期')).leading, Icons.star);
    expect(label('取消收藏'), findsOneWidget);
    await choose(t, '排序方式');
    expect(t.getRect(label('大小')).left, greaterThan(t.getRect(find.byType(AndroidMenu)).right));
    await Evidence.save(t, key, 'm2-menu-sort');
    await choose(t, '大小');
    expect(label('按大小排序'), findsOneWidget);
    expect(t.getCenter(tile('项目排期')).dy, lessThan(t.getCenter(tile('会议纪要')).dy));
    expect(t.widget<AndroidListTile>(tile('项目排期')).selected, isTrue);
    await choose(t, '会议纪要');
    expect(label('收藏'), findsOneWidget);
    expect(t.widget<AndroidListTile>(tile('项目排期')).leading, Icons.star);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('覆盖行尾的菜单在原处退场，文件可以连续下移和上移', (t) async {
    await Evidence.mount(t, GalleryApp(initialPage: Exhibit.named('popup_menu')), const Size(1085, 720));
    await t.tapAt(t.getCenter(find.byType(AndroidSelect<PopupPlacement>)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey(PopupPlacement.bottomStart)));
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(find.byType(AndroidSwitch)));
    await t.pumpAndSettle();
    final button = find.descendant(of: tile('会议纪要'), matching: find.byType(AndroidPopupMenu));
    final menu = find.byType(AndroidMenu);
    final first = t.getRect(button);
    final other = find.descendant(of: tile('项目排期'), matching: find.byType(AndroidPopupMenu));
    final second = t.getRect(other);
    for (final action in ['下移', '上移']) {
      await t.tap(button);
      await t.pumpAndSettle();
      final popup = Popup.of(t.element(menu));
      final before = t.getRect(menu);
      final anchor = popup.geometry!.anchorRect;
      final start = t.getRect(button);
      await t.tap(label(action));
      await t.pump();
      expect(popup.isOpen, isFalse);
      expect(t.getRect(menu), before);
      expect(t.getRect(button), start);
      expect(label(action).hitTestable(), findsNothing);
      await t.pump(const .new(milliseconds: 60));
      expect(popup.geometry!.anchorRect, anchor);
      expect(t.getRect(menu), before);
      expect(t.getRect(button).top, inExclusiveRange(first.top, second.top));
      expect(other.hitTestable(), findsNothing, reason: '让位行淡出时不能误点隐藏的菜单按钮');
      await t.pump(const .new(milliseconds: 70));
      expect(menu, findsNothing);
      await t.pumpAndSettle();
      expect(t.getRect(button), action == '下移' ? second : first);
      expect(other.hitTestable(), findsOneWidget);
    }
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(label('下移'));
    await t.pump();
    expect(t.getRect(button), second);
    await t.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('移动端：行尾打开菜单，收藏状态和可用移动方向跟随文件', (t) async {
    final key = await Evidence.mount(
      t,
      GalleryApp(initialPage: Exhibit.named('popup_menu'), initialDark: true, initialRtl: true),
      const Size(360, 844),
      scale: 1.15,
    );
    final button = find.descendant(of: tile('会议纪要'), matching: find.byType(AndroidPopupMenu));
    expect(t.getSize(button), const Size.square(48));
    Future<void> open() async {
      await t.tap(button);
      await t.pumpAndSettle();
      final panel = t.getRect(find.byType(AndroidMenu));
      expect(panel.left, greaterThanOrEqualTo(8));
      expect(panel.right, lessThanOrEqualTo(352));
    }

    await open();
    await choose(t, '收藏');
    expect(find.byType(AndroidMenu), findsNothing);
    await open();
    await choose(t, '下移');
    expect(t.getCenter(tile('会议纪要')).dy, greaterThan(t.getCenter(tile('项目排期')).dy));
    await open();
    expect(label('取消收藏'), findsOneWidget);
    expect(label('上移'), findsOneWidget);
    await Evidence.save(t, key, 'm2-popup_menu-open-rtl');
    await choose(t, '取消收藏');
    expect(find.byType(AndroidMenu), findsNothing);
  });

  testWidgets('菜单栏：触屏进入导出子菜单并执行，返回时面板关闭', (t) async {
    await Evidence.mount(t, GalleryApp(initialPage: Exhibit.named('menu_bar')), const Size(390, 844));
    await choose(t, '文件');
    await choose(t, '导出');
    await choose(t, 'PDF');
    expect(t.widget<AndroidListTile>(tile('行程安排')).subtitle, '导出 PDF');
    expect(find.byType(AndroidMenu), findsNothing);
  }, variant: TargetPlatformVariant.only(.android));
}
