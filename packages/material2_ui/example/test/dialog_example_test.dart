import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart' show ScrollScope, Div, M2Checkbox, M2Radio;

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  Future<GlobalKey> mount(WidgetTester tester, {bool narrow = false}) => Evidence.mount(
    tester,
    GalleryApp(initialPage: Exhibit.named('dialog'), initialDark: narrow, initialRtl: narrow),
    narrow ? const Size(320, 760) : const Size(1240, 920),
    scale: narrow ? 1.5 : 1,
  );

  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  Future<void> press(WidgetTester tester, String name) async {
    final target = label(name);
    await ScrollScope.reveal(tester.element(target));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(target));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('城市单选只设一个焦点入口，方向键预览，Esc 不交付，确认才写回', (tester) async {
    final root = await mount(tester, narrow: true);
    final choices = find.byType(M2Radio<String>);
    await press(tester, '单选');
    expect(choices, findsNWidgets(8));
    await send(tester, LogicalKeyboardKey.tab);
    await send(tester, LogicalKeyboardKey.arrowDown);
    final outline = find.byWidgetPredicate((w) => w is Div && w.style?.outline != null);
    final focused = find.descendant(of: choices.at(1), matching: outline);
    expect(focused, findsOneWidget);
    expect(
      tester.getRect(choices.at(1)).right - tester.getRect(focused).right,
      closeTo(0, 1),
      reason: 'RTL 整行单选的标记必须对齐右侧起边，不能只有文字和标记互换',
    );
    await Evidence.save(tester, root, 'm2-dialog-radio-focus');
    await send(tester, LogicalKeyboardKey.escape);
    expect(choices, findsNothing);
    expect(label('城市：杭州'), findsOneWidget);
    await press(tester, '单选');
    await send(tester, LogicalKeyboardKey.tab);
    await send(tester, LogicalKeyboardKey.arrowUp);
    expect(find.descendant(of: choices.last, matching: outline), findsOneWidget);
    await send(tester, LogicalKeyboardKey.tab);
    await send(tester, LogicalKeyboardKey.tab);
    await send(tester, LogicalKeyboardKey.enter);
    expect(choices, findsNothing);
    expect(label('城市：广州'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('点击城市与相册的整行空白同样选中；取消不泄漏草稿', (tester) async {
    await mount(tester);
    for (final multiple in [false, true]) {
      await press(tester, multiple ? '多选' : '单选');
      final options = multiple ? find.byType(M2Checkbox<String>) : find.byType(M2Radio<String>);
      final item = tester.getRect(options.at(1));
      expect(item.width, greaterThan(200));
      await tester.tapAt(item.centerRight - const Offset(4, 0));
      await tester.pumpAndSettle();
      await press(tester, '取消');
      expect(label(multiple ? '尚未选择相册' : '城市：杭州'), findsOneWidget);
      await press(tester, multiple ? '多选' : '单选');
      await tester.tapAt(item.centerRight - const Offset(4, 0));
      await tester.pumpAndSettle();
      await press(tester, '完成');
      expect(label(multiple ? '相册：周末街拍' : '城市：上海'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }
  });
}
