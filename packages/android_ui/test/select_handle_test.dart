import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final field = find.byType(AndroidInput);
  final handles = find.byKey(const ValueKey('selection-handle-visual'));
  final clear = find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '清除选择');
  for (final direction in TextDirection.values) {
    testWidgets('$direction 拖动检索选区不关闭面板或回填标签，清空及外部点击正常', (tester) async {
      final key = GlobalKey<SelectState<String>>();
      final queries = <String>[], opened = <bool>[];
      final values = <String?>[];
      final outside = FocusNode();
      addTearDown(outside.dispose);
      Widget page({bool disabled = false}) => AndroidTestHost.build(
        SizedBox(
          width: 290,
          child: Column(
            mainAxisSize: .min,
            children: [
              AndroidInput(focusNode: outside),
              const SizedBox(height: 48),
              AndroidSelect<String>(
                key: key,
                searchable: true,
                clearable: true,
                disabled: disabled,
                value: 'old',
                onQueryChanged: queries.add,
                onOpenChanged: opened.add,
                onChanged: values.add,
                options: const [
                  SelectOption(value: 'old', label: '杭州'),
                  SelectOption(value: 'new', label: 'abcde'),
                ],
              ),
            ],
          ),
        ),
        direction: direction,
      );
      await tester.pumpWidget(page());
      final state = key.currentState!, input = state.searchInputKey.currentState!;
      await tester.tapAt(tester.getCenter(field.last) + Offset(direction == TextDirection.rtl ? 60 : -60, 0));
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('abcde');
      await tester.pumpAndSettle();
      Offset caret(int index) => input.rectAtOffset(index, global: true)!.center;
      await tester.longPressAt(caret(2));
      await tester.pumpAndSettle();
      input.setSelection(const TextSelection(baseOffset: 1, extentOffset: 2));
      await tester.pumpAndSettle();
      expect(handles, findsNWidgets(2));
      final press = await tester.startGesture(tester.getCenter(handles.last));
      await tester.pump();
      expect(state.isOpen, isTrue);
      expect(input.text, 'abcde');
      await press.moveBy(caret(4) - caret(2));
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();
      expect(input.selection.start, 1);
      expect(input.selection.end, 4);
      expect(state.isOpen, isTrue);
      expect(state.query, 'abcde');
      expect(queries, ['abcde']);
      expect(opened, [true]);
      expect(values, isEmpty);
      expect(state.value, 'old');
      expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(state.isOpen, isTrue);
      expect(values, [null]);
      expect(input.text, isEmpty);
      expect(handles, findsNothing);
      await tester.tap(field.first);
      await tester.pumpAndSettle();
      expect(outside.hasPrimaryFocus, isTrue);
      expect(opened, [true, false]);
      expect(state.isOpen, isFalse);
      await tester.pumpWidget(page(disabled: true));
      await tester.tap(field.last);
      await tester.pumpAndSettle();
      expect(state.isOpen, isFalse);
      expect(state.triggerFocusNode.hasFocus, isFalse);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  }
}
