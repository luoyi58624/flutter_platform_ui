import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  final freight = find.byType(M2InputNumber).last;
  final reset = find.byWidgetPredicate((w) => w is M2Button && w.child == '重置');
  final total = find.byWidgetPredicate((w) => w is Div && w.child == '合计 ¥105.00');

  Future<void> tap(WidgetTester tester, Finder target) async {
    await ScrollScope.reveal(tester.element(target));
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('订单重置清除上轮试算历史，不能用撤销带回候选；普通改价仍可撤销', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('input_number'), initialDark: true, initialRtl: true),
      const Size(840, 810),
    );
    InputNumberState editor() => tester.state<InputNumberState>(freight);
    Future<void> undo() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await tap(tester, freight);
    tester.testTextInput.enterText('24');
    await tester.pumpAndSettle();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '26',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(editor().isComposing, isTrue);
    expect(editor().value, 24);
    await tap(tester, reset);
    expect(editor().isComposing, isFalse);
    expect(editor().text, '8.00');
    expect(total, findsOneWidget);
    await tap(tester, freight);
    await undo();
    expect(editor().value, 8);
    expect(total, findsOneWidget);
    await Evidence.save(tester, key, 'm2-order-reset-undo');
    tester.testTextInput.enterText('17');
    await tester.pumpAndSettle();
    expect(editor().value, 17);
    await undo();
    expect(editor().value, 8);
    expect(total, findsOneWidget);

    // 与默认值相同的模型不会触发 ValueNotifier 通知；重置仍须作废旧的重做分支。
    await tap(tester, reset);
    await tap(tester, freight);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(editor().value, 8);
    expect(total, findsOneWidget);
  });
}
