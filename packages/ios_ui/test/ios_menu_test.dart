import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
  Widget host(Widget child, {CupertinoVersion version = .ios26, double width = 326}) {
    Components.instance = CupertinoComponents(version: version);
    return App(
      child: CupertinoApp(
        home: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );
  }

  testWidgets('菜单按钮展示分组和勾选值，滑过禁用项松手时只选择当前可用项', (tester) async {
    final calls = <String>[];
    final changes = <bool>[];
    Widget menu(bool disabled) => host(
      CupertinoMenuButton(
        disabled: disabled,
        onOpenChanged: changes.add,
        items: [
          const .group('Sort'),
          .new(child: 'Date', selected: true, onPressed: () => calls.add('date')),
          .new(child: 'Count', disabled: true, onPressed: () => calls.add('count')),
          .new(child: 'Title', selected: false, onPressed: () => calls.add('title')),
          const .divider(),
          .new(child: 'Delete', isDestructiveAction: true, onPressed: () => calls.add('delete')),
        ],
        child: 'Options',
      ),
    );
    await tester.pumpWidget(menu(false));
    await tester.pumpAndSettle();
    await tester.tap(label('Options'));
    await tester.pumpAndSettle();
    expect(label('Sort'), findsOneWidget);
    final finger = await tester.startGesture(tester.getCenter(label('Date')));
    await finger.moveTo(tester.getCenter(label('Count')));
    await finger.moveTo(tester.getCenter(label('Title')));
    await finger.up();
    await tester.pumpAndSettle();
    expect(calls, ['title']);
    expect(changes, [true, false]);
    await tester.tap(label('Options'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(menu(true));
    await tester.pumpAndSettle();
    expect(label('Sort'), findsNothing);
  });

  testWidgets('手动锚点支持子菜单和 Escape，空列表不展开', (tester) async {
    final key = GlobalKey<PopupState>();
    int calls = 0;
    Widget anchor(bool empty) => host(
      CupertinoMenuAnchor(
        popupKey: key,
        triggers: const {},
        items: [
          if (!empty)
            .new(
              child: 'Move',
              children: [.new(child: 'Work', onPressed: () => calls++)],
            ),
        ],
        child: const Div(child: 'Anchor'),
      ),
    );
    await tester.pumpWidget(anchor(true));
    await tester.pumpAndSettle();
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    await tester.pumpWidget(anchor(false));
    await tester.pumpAndSettle();
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(label('Move'));
    await tester.pumpAndSettle();
    expect(label('Work'), findsOneWidget);
    await tester.tap(label('Work'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(key.currentState!.isOpen, isFalse);
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('气泡在页面底部翻转方向，关闭按钮只关闭自身，点外部也能收起', (tester) async {
    final states = <bool>[];
    Components.instance = const CupertinoComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: CupertinoApp(
          home: Column(
            mainAxisAlignment: .end,
            children: [
              CupertinoPopover(
                width: 210,
                onOpenChanged: states.add,
                builder: (_, close) => Button(onTap: (_) => close(), child: 'Done'),
                child: const Div(
                  style: .new(padding: .all(14)),
                  child: 'Open',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final outside in [false, true]) {
      await tester.tap(label('Open'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(label('Done')).dy, lessThan(tester.getCenter(label('Open')).dy));
      if (outside) {
        await tester.tapAt(const .new(12, 12));
      } else {
        await tester.tap(label('Done'));
      }
      await tester.pumpAndSettle();
      expect(label('Done'), findsNothing);
      expect(label('Open'), findsOneWidget);
    }
    expect(states, [true, false, true, false]);
  });

  testWidgets('提示气泡长按显示，自动消失；未绘制材质时仍然裁剪', (tester) async {
    await tester.pumpWidget(
      host(
        const CupertinoPopupSurface(
          isSurfacePainted: false,
          child: CupertinoTooltip(
            message: 'Sort by date',
            child: Div(child: 'Target'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(label('Sort by date'), findsNothing);
    await tester.longPressAt(tester.getCenter(label('Target')));
    await tester.pumpAndSettle();
    expect(label('Sort by date'), findsOneWidget);
    await tester.pump(const .new(seconds: 4));
    await tester.pumpAndSettle();
    expect(label('Sort by date'), findsNothing);
  });

  for (final version in CupertinoVersion.values) {
    testWidgets('$version 关闭跟随时工具栏组内可滑选，跨组取消，窄屏更多菜单保留命令', (tester) async {
      final calls = <String>[];
      Widget bar(double width) => host(
        CupertinoToolbar(
          followFinger: false,
          moreLabel: 'More',
          items: [
            .new(label: 'A', onPressed: () => calls.add('A')),
            .new(label: 'B', onPressed: () => calls.add('B')),
            const .spacer(),
            .new(label: 'C', onPressed: () => calls.add('C')),
            const .new(label: 'D', onPressed: null),
          ],
        ),
        version: version,
        width: width,
      );
      await tester.pumpWidget(bar(320));
      await tester.pumpAndSettle();
      for (final dest in ['B', 'C']) {
        final finger = await tester.startGesture(tester.getCenter(label('A')));
        await finger.moveTo(tester.getCenter(label('B')));
        await finger.moveTo(tester.getCenter(label(dest)));
        await finger.up();
        await tester.pumpAndSettle();
      }
      expect(calls, ['B']);
      await tester.pumpWidget(bar(154));
      await tester.pumpAndSettle();
      expect(label('B'), findsNothing);
      await tester.tap(find.byType(CupertinoMenuAnchor));
      await tester.pumpAndSettle();
      await tester.tap(label('C'));
      await tester.pumpAndSettle();
      expect(calls, ['B', 'C']);
      await tester.pumpWidget(bar(320));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoMenuAnchor), findsNothing);
    });

    testWidgets('$version 工具栏默认越界跟随且收纳后不串组，更多与破坏性操作必须实际命中', (tester) async {
      final calls = <String>[];
      Widget bar(double width) => host(
        CupertinoToolbar(
          items: [
            .new(label: 'A', onPressed: () => calls.add('A')),
            const .spacer(),
            .new(label: 'B', onPressed: () => calls.add('B')),
            .new(label: 'Delete', isDestructiveAction: true, onPressed: () => calls.add('Delete')),
            const .new(label: 'D', onPressed: null),
            const .new(label: 'E', onPressed: null),
          ],
        ),
        version: version,
        width: width,
      );
      Offset center(String s) => tester.getCenter(label(s));
      Future<void> slide(String start, Offset to) async {
        final drag = await tester.startGesture(center(start));
        await drag.moveTo(to);
        await drag.up();
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(bar(345));
      await tester.pumpAndSettle();
      await slide('B', center('Delete').translate(0, -100));
      await slide('B', center('D').translate(0, -100));
      expect(calls, isEmpty);
      await slide('B', center('Delete'));
      expect(calls, ['Delete']);
      await tester.pumpWidget(bar(201));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoMenuAnchor), findsOneWidget);
      expect(label('Delete'), findsNothing);
      await slide('A', center('B').translate(0, -100));
      expect(calls, ['Delete', 'A']);
      await slide('B', tester.getCenter(find.byType(CupertinoMenuAnchor)).translate(0, -100));
      expect(label('Delete'), findsNothing);
      expect(calls, ['Delete', 'A']);
    });
  }
}
