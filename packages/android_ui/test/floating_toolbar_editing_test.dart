import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('真实输入选区复制、剪切和粘贴保留编辑焦点、输入法及正确选区', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    var clipboard = 'clipboard';
    messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      switch (call.method) {
        case 'Clipboard.setData':
          clipboard = (call.arguments as Map)['text'] as String;
        case 'Clipboard.getData':
          return {'text': clipboard};
        case 'Clipboard.hasStrings':
          return {'value': clipboard.isNotEmpty};
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      messenger.setMockMethodCallHandler(SystemChannels.processText, null);
    });
    final focus = FocusNode();
    final key = GlobalKey<InputState>();
    addTearDown(focus.dispose);
    final model = ValueNotifier('alpha bravo charlie');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 300,
          child: Input(key: key, focusNode: focus, modelValue: model),
        ),
      ),
    );
    final state = key.currentState!;
    Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);
    Future<void> show() async {
      state.setSelection(TextSelection.collapsed(offset: state.text.length));
      await tester.pumpAndSettle();
      final editor = find.byWidgetPredicate((w) => w is Editable);
      await tester.longPressAt(tester.getTopLeft(editor) + Offset(20, 15));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingToolbar), findsOneWidget);
      expect(state.selection.isCollapsed, false);
    }

    await show();
    final selected = state.selection.textInside(state.text);
    final selection = state.selection;
    await tester.tap(label('Copy'));
    await tester.pumpAndSettle();
    expect(clipboard, selected);
    expect(state.selection, selection);
    expect(focus.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
    await show();
    final beforeCut = state.text;
    final cut = state.selection;
    await tester.tap(label('Cut'));
    await tester.pumpAndSettle();
    expect(state.text, beforeCut.replaceRange(cut.start, cut.end, ''));
    expect(state.selection, TextSelection.collapsed(offset: cut.start));
    expect(focus.hasPrimaryFocus, true);
    await show();
    final beforePaste = state.text;
    final replace = state.selection;
    final pasted = clipboard;
    await tester.tap(label('Paste'));
    await tester.pumpAndSettle();
    expect(state.text, beforePaste.replaceRange(replace.start, replace.end, pasted));
    expect(state.selection, TextSelection.collapsed(offset: replace.start + pasted.length));
    expect(focus.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
}
