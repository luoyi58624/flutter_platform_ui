import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  const options = [
    SelectOption(value: 1, label: '研发'),
    SelectOption(value: 2, label: 'QA, UX'),
    SelectOption(value: 3, label: '市场推广'),
  ];
  const chosen = [2, 1, 3];
  const full = 'QA, UX, 研发, 市场推广';
  final field = find.byType(AndroidInput);
  final compact = allOf(contains('QA, UX'), contains('+2'), isNot(contains('研发')));
  final summary = find.byWidgetPredicate((w) => w is Div && w.child is String && (w.child! as String).contains('+2'));
  for (final direction in TextDirection.values) {
    testWidgets('$direction 多选按模型首项压缩带逗号的标签，单项、复制、组字、清除保持原值通道', (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        if (call.method == 'Clipboard.hasStrings') return {'value': copied != null};
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final model = ValueNotifier<List<int>>(chosen);
      final width = ValueNotifier<double>(320);
      addTearDown(model.dispose);
      addTearDown(width.dispose);
      final select = GlobalKey<SelectState<int>>();
      final queries = <String>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          ValueListenableBuilder(
            valueListenable: width,
            builder: (context, w, _) => SizedBox(
              width: w,
              child: AndroidSelect<int>.multi(
                key: select,
                modelValues: model,
                options: options,
                clearable: true,
                searchable: true,
                placeholder: '选择团队',
                onQueryChanged: queries.add,
              ),
            ),
          ),
          direction: direction,
          brightness: direction == TextDirection.rtl ? .dark : .light,
        ),
      );
      await tester.pumpAndSettle();
      final state = select.currentState!, editor = state.searchInputKey.currentState!;
      final semantics = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
      void verify() {
        final label = tester.widget<Div>(summary).child! as String;
        expect(label, compact);
        expect(state.displayText, full);
        expect(editor.text, full);
        expect(tester.getSemantics(semantics).value, full);
        expect(find.bySemanticsLabel(label), findsNothing);
      }

      verify();
      model.value = const [1];
      await tester.pumpAndSettle();
      expect(editor.text, '研发');
      expect(summary, findsNothing);
      model.value = chosen;
      await tester.pumpAndSettle();
      verify();
      state.triggerFocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(summary, findsNothing);
      expect(editor.selection, TextSelection(baseOffset: 0, extentOffset: full.length));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(copied, full);
      state.open();
      await tester.pumpAndSettle();
      expect(editor.text, isEmpty);
      expect(tester.widget<AndroidInput>(field).placeholder, compact);
      width.value = 550;
      await tester.pump();
      expect(tester.widget<AndroidInput>(field).placeholder, full);
      width.value = 320;
      await tester.pump();
      expect(tester.widget<AndroidInput>(field).placeholder, compact);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'shi',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 0, end: 3),
        ),
      );
      await tester.pumpAndSettle();
      expect(editor.isComposing, isTrue);
      expect(editor.text, 'shi');
      expect(state.query, isEmpty);
      expect(model.value, chosen);
      await tester.tap(find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '清除选择'));
      await tester.pumpAndSettle();
      expect(state.searchInputKey.currentState, same(editor));
      expect(editor.isComposing, isFalse);
      expect(editor.text, isEmpty);
      expect(model.value, isEmpty);
      expect(queries, isEmpty);
      expect(tester.widget<AndroidInput>(field).placeholder, '选择团队');
      state.close();
      await tester.pumpAndSettle();
    });
  }
  testWidgets('首项本身超宽：切换模型顺序仍能区分楼号，展开与失焦均保留余量', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final model = ValueNotifier<List<int>>([29, 30, 31]);
    addTearDown(model.dispose);
    final key = GlobalKey<SelectState<int>>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: AndroidSelect<int>.multi(
            key: key,
            modelValues: model,
            clearable: true,
            searchable: true,
            style: const Style(padding: EdgeInsetsDirectional.only(start: 20, end: 6)),
            options: [
              for (final i in [29, 30, 31]) SelectOption(value: i, label: '杭州创意园 A 区 $i 栋'),
            ],
          ),
        ),
        direction: .rtl,
      ),
    );
    final state = key.currentState!;
    for (final first in [29, 30]) {
      model.value = [first, first == 29 ? 30 : 29, 31];
      await tester.pumpAndSettle();
      final expected = allOf(contains('$first'), contains('+2'));
      expect(tester.widget<Div>(summary).child, expected);
      expect(state.searchInputKey.currentState!.text, startsWith('杭州创意园 A 区 $first 栋, '));
      state.open();
      await tester.pumpAndSettle();
      expect(tester.widget<AndroidInput>(field).placeholder, expected);
      expect(state.searchInputKey.currentState!.text, isEmpty);
      state.close();
      state.triggerFocusNode.unfocus();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('普通多选仅在溢出时展示余量，读屏和宽栏保留完整业务标签', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    Widget scene(double width) => AndroidTestHost.build(
      SizedBox(
        width: width,
        child: AndroidSelect<int>.multi(
          key: key,
          options: options,
          values: chosen,
          clearable: true,
          semanticLabel: '团队',
        ),
      ),
      direction: .rtl,
    );
    await tester.pumpWidget(scene(264));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(summary).child, compact);
    final trigger = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '团队');
    expect(tester.getSemantics(trigger).value, full);
    expect(find.bySemanticsLabel(tester.widget<Div>(summary).child! as String), findsNothing);
    await tester.pumpWidget(scene(580));
    await tester.pumpAndSettle();
    expect(summary, findsNothing);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == full), findsOneWidget);
    expect(key.currentState!.values, chosen);
  });
}
