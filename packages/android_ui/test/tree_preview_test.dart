import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' hide Icon, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder row(int id) => find.byKey(ValueKey<Object>(id));
  String name(int id) => 'photo_journal_album_backups_${id.toString().padLeft(3, '0')}.dart';
  final hint = find.byType(AndroidTooltip);
  final files = [for (var i = 0; i < 5000; i++) TreeItem(value: i, label: i == 0 ? 'src' : name(i))];

  TreeController model(WidgetTester tester) {
    final focus = FocusNode();
    final data = TreeController(items: files, focusNode: focus);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      data.dispose();
      focus.dispose();
    });
    return data;
  }

  Future<void> pause(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  void preview(WidgetTester tester, int id) {
    final tip = tester.widget<AndroidTooltip>(hint);
    expect(tip.message, name(id));
    expect(tip.popupKey!.currentState!.isOpen, isTrue);
    expect(tester.getSemantics(row(id)).getSemanticsData().label, name(id));
    expect(find.semantics.byLabel(name(id)), findsOne, reason: '完整名称由行朗读一次，浮层不重复');
    expect(find.semantics.byPredicate((n) => n.tooltip == name(id)), findsNothing);
  }

  for (final dir in TextDirection.values) {
    testWidgets('同名前缀长文件停留才显示完整名称；移出、滚离与替换取消，不影响行命中 $dir', (tester) async {
      final data = model(tester);
      final calls = <Object>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 224,
            child: SizedBox(
              height: 240,
              child: Tree(
                controller: data,

                event: TreeEvent(onNodeTap: (item) => calls.add(item.value)),
              ),
            ),
          ),
          direction: dir,
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      final target = tester.getRect(row(2));
      await mouse.moveTo(target.center);
      await tester.pump(const Duration(milliseconds: 490));
      expect(hint, findsNothing);
      await mouse.moveTo(target.center + const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pumpAndSettle();
      preview(tester, 2);
      expect(tester.getRect(row(2)), target);
      expect(row(1).hitTestable(), findsOneWidget, reason: '鼠标移向相邻行时提示不拦截');
      expect(data.selectedKey, isNull);
      expect(data.focusNode!.hasFocus, isFalse);
      await mouse.moveTo(const Offset(10, 10));
      await pause(tester);
      expect(hint, findsNothing);
      await mouse.moveTo(tester.getCenter(row(0)));
      await pause(tester);
      expect(hint, findsNothing, reason: '短标签不残留弹层');
      await mouse.moveTo(target.center);
      await pause(tester);
      preview(tester, 2);
      await mouse.down(target.center);
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(calls, [2]);
      expect(data.focusNode!.hasPrimaryFocus, isTrue);
      expect(hint, findsNothing);
      await mouse.moveTo(tester.getCenter(row(3)));
      await pause(tester);
      preview(tester, 3);
      await data.scrollState!.scrollToEnd();
      await pause(tester);
      expect(hint, findsNothing);
      expect(row(3), findsNothing);
      await mouse.moveTo(tester.getCenter(row(4999)));
      await tester.pump(const Duration(milliseconds: 350));
      data.items = [const TreeItem(value: 4999, label: 'lib')];
      await pause(tester);
      expect(hint, findsNothing);
      expect(tester.takeException(), isNull);
      await mouse.removePointer();
    });
  }

  testWidgets('仅悬停时 Escape 收回文件名，焦点留在树外，同一行微移不重新打开', (tester) async {
    final data = model(tester)..selectedKey = 1;
    final before = FocusNode();
    addTearDown(before.dispose);
    var escapes = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        Column(
          mainAxisSize: .min,
          children: [
            Focus(
              focusNode: before,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) escapes++;
                return .ignored;
              },
              child: const SizedBox(height: 50, width: 120),
            ),
            SizedBox(
              width: 210,
              child: SizedBox(height: 240, child: Tree(controller: data)),
            ),
          ],
        ),
      ),
    );
    before.requestFocus();
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    final label = tester.getCenter(row(2));
    await mouse.moveTo(label);
    await pause(tester);
    preview(tester, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(hint, findsNothing);
    expect(before.hasPrimaryFocus, isTrue);
    expect(data.selectedKey, 1);
    expect(escapes, 0);
    await mouse.moveTo(label + const Offset(2, 0));
    await pause(tester);
    expect(hint, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(escapes, 1);
    await mouse.moveTo(tester.getCenter(row(3)));
    await pause(tester);
    preview(tester, 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
  });

  testWidgets('双倍字 RTL 五千行远跳只提示当前文件，连续键盘切换、Escape 与失焦不遗留面板', (tester) async {
    final data = model(tester);
    var builds = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 210,
            child: SizedBox(
              height: 216,
              child: Tree(
                controller: data,

                builder: (_, _) {
                  builds++;
                  return null;
                },
              ),
            ),
          ),
        ),
        direction: .rtl,
      ),
    );
    final focus = data.focusNode!..requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await pause(tester);
    preview(tester, 4998);
    expect(data.selectedKey, 4998);
    expect(builds, lessThan(40));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(focus.traversalDescendants, isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pause(tester);
    expect(hint, findsNothing);
    expect(data.selectedKey, 4998);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await pause(tester);
    preview(tester, 4999);
    focus.unfocus();
    await pause(tester);
    expect(hint, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tab 进入树时显露原选择，长提示不拦截相邻项点击，也不取代业务读屏名', (tester) async {
    final data = model(tester)..selectedKey = 4999;
    final before = FocusNode();
    addTearDown(before.dispose);
    const nameOverride = '最后一次正式发布';
    data.items = [...files.take(4999), TreeItem(value: 4999, label: name(4999), semanticLabel: nameOverride)];
    await tester.pumpWidget(
      AndroidTestHost.build(
        Column(
          mainAxisSize: .min,
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 50, width: 120)),
            SizedBox(
              width: 210,
              child: SizedBox(height: 240, child: Tree(controller: data)),
            ),
          ],
        ),
      ),
    );
    before.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await pause(tester);
    expect(data.focusNode!.hasPrimaryFocus, isTrue);
    expect(row(4999).hitTestable(), findsOneWidget);
    expect(tester.widget<AndroidTooltip>(hint).message, name(4999));
    expect(find.semantics.byLabel(nameOverride), findsOne);
    expect(find.semantics.byLabel(name(4999)), findsNothing);
    await tester.tap(row(4998));
    await pause(tester);
    expect(data.selectedKey, 4998);
    expect(hint, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('当前行标签变得能完整显示时收回提示，重设窗口后不回显旧文件', (tester) async {
    final data = model(tester);
    const surface = Color(0xffd3efff);
    final width = ValueNotifier<double>(180);
    addTearDown(width.dispose);
    data.items = [const TreeItem(value: 1, label: 'album_page_001.dart')];
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: const .new(
            vars: {Tokens.tooltip: TooltipThemeData(style: .new(bgColor: surface))},
          ),
          child: ValueListenableBuilder<double>(
            valueListenable: width,
            builder: (_, value, child) => SizedBox(width: value, child: child),
            child: Tree(controller: data),
          ),
        ),
      ),
    );
    data.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await pause(tester);
    expect(tester.widget<AndroidTooltip>(hint).popupKey!.currentState!.isOpen, isTrue);
    expect(find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == surface), findsOneWidget);
    width.value = 520;
    await pause(tester);
    expect(hint, findsNothing);
    width.value = 180;
    await pause(tester);
    expect(hint, findsNothing);
  });
}
