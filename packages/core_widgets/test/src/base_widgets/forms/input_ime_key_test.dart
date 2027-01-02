import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.windows);
  testWidgets('方向键和确认键交给候选窗，不让 WidgetsApp 转移焦点或上层快捷键误提交', (tester) async {
    final input = FocusNode(), previous = FocusNode();
    addTearDown(input.dispose);
    addTearDown(previous.dispose);
    final changes = <String>[], submitted = <String>[];
    final model = ValueNotifier('D');
    addTearDown(model.dispose);
    final ancestor = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 260,
            child: Div(
              event: Event(
                onKeyDown: (e) => ancestor.add(e.logicalKey),
                onKeyRepeat: (e) => ancestor.add(e.logicalKey),
              ),
              child: Column(
                mainAxisSize: .min,
                children: [
                  Focus(focusNode: previous, child: const SizedBox(width: 120, height: 44)),
                  Input(modelValue: model, focusNode: input, onSubmitted: submitted.add, onChanged: changes.add),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    input.requestFocus();
    await tester.pump();
    final state = tester.state<InputState>(find.byType(Input));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Dar',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 1, end: 3),
      ),
    );
    await tester.pump();
    expect(state.isComposing, isTrue);
    for (final key in [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.pageDown,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.escape,
    ]) {
      final handled = await tester.sendKeyDownEvent(key);
      final repeated = await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      expect(input.hasPrimaryFocus, isTrue, reason: key.debugName);
      expect(handled, isFalse, reason: '平台必须仍有机会选词');
      expect(repeated, isFalse);
      expect(state.isComposing, isTrue);
      expect(state.text, 'Dar');
      expect(ancestor, isEmpty);
      expect(changes, isEmpty);
      expect(submitted, isEmpty);
    }
    tester.testTextInput.enterText('Dart');
    await tester.pump();
    expect(state.isComposing, isFalse);
    expect(changes, ['Dart']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(submitted, ['Dart']);
  }, variant: desktop);

  testWidgets('编辑器前置回调的 skipRemainingHandlers 只交还平台，普通 Tab 仍做焦点遍历', (tester) async {
    final input = FocusNode(), next = FocusNode();
    addTearDown(input.dispose);
    addTearDown(next.dispose);
    final log = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 260,
            child: Focus(
              canRequestFocus: false,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent) log.add(event.logicalKey);
                return .ignored;
              },
              child: Column(
                mainAxisSize: .min,
                children: [
                  Input(
                    focusNode: input,
                    onKeyEvent: (_, event) =>
                        event.logicalKey == LogicalKeyboardKey.f2 ? .skipRemainingHandlers : .ignored,
                  ),
                  Focus(focusNode: next, child: const SizedBox(width: 120, height: 44)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    input.requestFocus();
    await tester.pump();
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.f2), isFalse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f2);
    expect(log, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(next.hasPrimaryFocus, isTrue);
    expect(log, [LogicalKeyboardKey.tab]);
  }, variant: desktop);

  testWidgets('普通 Div 的 stopPropagation 不拦 Flutter，preventDefault 不截断渲染链冒泡', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final flutterKeys = <LogicalKeyboardKey>[], divKeys = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) flutterKeys.add(event.logicalKey);
              return .ignored;
            },
            child: Div(
              event: Event(onKeyDown: (e) => divKeys.add(e.logicalKey)),
              child: Div(
                focusNode: node,
                style: const Style(width: 140, height: 40),
                event: Event(
                  onKeyDown: (e) {
                    if (e.logicalKey == LogicalKeyboardKey.f2) e.stopPropagation();
                    if (e.logicalKey == LogicalKeyboardKey.f3) e.preventDefault();
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.f2), isFalse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f2);
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.f3), isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f3);
    expect(flutterKeys, [LogicalKeyboardKey.f2]);
    expect(divKeys, [LogicalKeyboardKey.f3]);
  }, variant: desktop);
}
