import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../cores/div/support/el_test_app.dart';

void main() {
  const target = Div(style: Style(width: 60, height: 40, bgColor: Color(0xffeeeeee)));
  final trigger = find.byWidget(target);
  final panel = find.byType(Menu);
  Finder label(String title) => find.byWidgetPredicate((widget) => widget is Text && widget.data == title);

  testWidgets('自定义外壳不绕过空菜单门禁，动态数据仍在打开时读取', (tester) async {
    var items = <MenuItem>[];
    final key = GlobalKey<PopupState>();
    var builds = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            getMenus: () => items,
            popupBuilder: (context, child) {
              builds++;
              return child;
            },
            child: target,
          ),
        ),
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(builds, 0);
    items = [MenuItem(title: '动态命令')];
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(label('动态命令'), findsOneWidget);
    expect(builds, greaterThan(0));
    await tester.tap(label('动态命令'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('已有控件持焦时，自定义内容也接管 Escape，关闭归还原焦点', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            builder: (_) => SizedBox(width: 100, height: 60),
            child: Focus(focusNode: focus, autofocus: true, child: target),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
  });

  testWidgets('自定义面板把焦点还给 Div 触发器后，仍由目标侧事件接收 Escape', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            builder: (_) => SizedBox(width: 100, height: 60),
            child: Div(focusNode: focus, autofocus: true, child: target),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isFalse);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(key.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('桌面指针展开父命令后 Escape 只退出一级，不越过内部菜单先关闭整组', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            onOpenChanged: changes.add,
            menus: const [
              MenuItem(
                title: '查看',
                children: [MenuItem(title: '列表')],
              ),
            ],
            child: target,
          ),
        ),
      ),
    );
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      changes.clear();
      await tester.tap(trigger, kind: kind);
      await tester.pumpAndSettle();
      await tester.tap(label('查看'), kind: kind);
      await tester.pumpAndSettle();
      expect(panel, findsNWidgets(2));
      expect(label('列表'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(label('查看'), findsOneWidget);
      expect(label('列表'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(changes, [true, false]);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('弹出菜单过渡只读取实例，显式清空后停用动画', (tester) async {
    Future<PopupTransition?> resolve({PopupTransition? transition}) async {
      await tester.pumpWidget(
        ElTestApp(
          home: PopupMenu(transition: transition, child: target),
        ),
      );
      return tester.widget<Popup>(find.byType(Popup)).transition;
    }

    expect(await resolve(), isNull);
    const local = PopupTransition.expand();
    expect(await resolve(transition: local), same(local));
    expect(await resolve(), isNull);
  });

  testWidgets('点击在目标下方打开，合并预设和局部样式，先执行命令再关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            style: const MenuStyle(itemStyle: Style(minHeight: 46)).merge(const MenuStyle(style: Style(width: 180))),
            onOpenChanged: (open) => events.add(open ? '打开' : '关闭'),
            menus: [
              MenuItem(
                title: '复制',
                onPressed: () {
                  expect(key.currentState!.isOpen, isTrue);
                  events.add('复制');
                },
              ),
            ],
            child: target,
          ),
        ),
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final menu = tester.widget<Menu>(panel);
    expect(menu.style.itemStyle?.minHeight, 46);
    expect(menu.style.style?.width, 180);
    expect(key.currentState!.geometry!.panelRect.topCenter, tester.getBottomLeft(trigger) + const Offset(30, 4));
    await tester.tap(label('复制'));
    await tester.pumpAndSettle();
    expect(events, ['打开', '复制', '关闭']);
    expect(panel, findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.windows}));

  testWidgets('空菜单不打开，按需读取菜单项，空回调、Escape 和面板外点击都可关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    var items = const <MenuItem>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(popupKey: key, getMenus: () => items, child: target),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(key.currentState!.isOpen, items.isNotEmpty);
    }

    await open();
    expect(panel, findsNothing);
    items = const [MenuItem(title: '查看')];
    await open();
    await tester.tap(label('查看'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await open();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await open();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });

  testWidgets('空触发集合手动开闭，自定义面板优先于菜单项，居中时忽略间距', (tester) async {
    const content = SizedBox(width: 100, height: 50);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: PopupMenu(
              popupKey: key,
              placement: .center,
              triggers: const {},
              transition: const .slide(),
              getMenus: () => fail('自定义内容不应访问菜单项'),
              popupBuilder: (_, child) => Padding(padding: const .all(10), child: child),
              builder: (context) => Button(
                style: const .new(padding: .zero),
                onTap: (_) => Popup.of(context).close(),
                child: content,
              ),
              child: target,
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(trigger));
    await tester.pump();
    expect(find.byWidget(content), findsNothing);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(key.currentState!.geometry!.panelRect.size, const Size(120, 70));
    expect(tester.getCenter(find.byWidget(content)), tester.getCenter(trigger));
    await tester.tap(find.byType(Button));
    await tester.pumpAndSettle();
    expect(find.byWidget(content), findsNothing);
  });

  testWidgets('底部空间不足时向上展开，进场中途关闭从当前尺寸收回', (tester) async {
    const content = SizedBox(width: 180, height: 100);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: const Style(alignment: .bottomCenter),
          child: PopupMenu(
            popupKey: key,
            transition: const PopupTransition.connected(),
            builder: (_) => content,
            child: target,
          ),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final panel = find.byWidget(content);
    double width() => tester.getTopRight(panel).dx - tester.getTopLeft(panel).dx;
    final partial = width();
    expect(partial, inExclusiveRange(60, 180));
    final anchor = tester.getTopLeft(trigger).dy;
    expect(key.currentState!.geometry!.panelRect.bottom, closeTo(anchor - 4, .01));
    expect(tester.getBottomLeft(panel).dy, inInclusiveRange(anchor - 4, anchor));
    key.currentState!.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(width(), inExclusiveRange(60, partial));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });
}
