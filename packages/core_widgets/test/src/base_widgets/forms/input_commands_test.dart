import 'dart:async';

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

class _Password extends Input {
  const _Password(this.reveal) : super(value: 'abc', autofocus: true, obscureText: true, obscuringCharacter: '\u200b');

  final bool reveal;

  @override
  InputState createState() => _PasswordState();
}

class _PasswordState extends InputState {
  @override
  bool get revealObscuredText => (widget as _Password).reveal;
}

void main() {
  late String clipboard;
  Completer<void>? wait;
  setUp(() {
    clipboard = '';
    wait = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        await wait?.future;
        clipboard = (call.arguments as Map)['text'] as String;
      }
      if (call.method == 'Clipboard.getData') {
        await wait?.future;
        return {'text': clipboard};
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  Future<InputState> mount(WidgetTester t, Input input) async {
    await t.pumpWidget(
      ElTestApp(
        home: Center(child: SizedBox(width: 240, child: input)),
      ),
    );
    await t.pump();
    return t.state<InputState>(find.byType(Input));
  }

  testWidgets('菜单复制、剪切、粘贴共用输入规则和撤销分组，不要求菜单退回焦点', (t) async {
    final model = ValueNotifier('项目 A');
    addTearDown(model.dispose);
    final state = await mount(t, Input(modelValue: model, maxLength: 5));
    state.setSelection(const TextSelection(baseOffset: 0, extentOffset: 2));
    await state.copySelection();
    expect(clipboard, '项目');
    expect(state.canUndo, false);
    await state.cutSelection();
    expect(model.value, ' A');
    clipboard = '文\n件列表';
    await state.pasteText();
    expect(model.value, '文件列 A');
    expect(state.undo(), true);
    expect(model.value, ' A');
    expect(state.undo(), true);
    expect(model.value, '项目 A');
  });

  testWidgets('等待平台写入时移动选区，或等待读取时换绑，不能改写新编辑内容', (t) async {
    final state = await mount(t, const Input(value: 'abc'));
    state.selectAll();
    wait = Completer();
    final cut = state.cutSelection();
    state.setSelection(const TextSelection(baseOffset: 0, extentOffset: 1));
    wait!.complete();
    await cut;
    expect(clipboard, 'abc');
    expect(state.text, 'abc');
    wait = Completer();
    final paste = state.pasteText();
    final next = ValueNotifier('其他记录');
    addTearDown(next.dispose);
    expect(await mount(t, Input(modelValue: next)), same(state));
    wait!.complete();
    await paste;
    expect(next.value, '其他记录');
    expect(state.text, '其他记录');
  });

  testWidgets('只揭示字形时保留输入法遮蔽、读屏掩码、复制限制与原选区', (t) async {
    Future<void> show(bool reveal) async {
      await t.pumpWidget(
        ElTestApp(
          home: Center(child: SizedBox(width: 240, child: _Password(reveal))),
        ),
      );
      await t.pump();
    }

    await show(false);
    final state = t.state<InputState>(find.byType(_Password));
    state.selectAll();
    await t.pump();
    final before = state.selection;
    final hidden = state.rectAtOffset(3)!.left;
    await show(true);
    expect(state.rectAtOffset(3)!.left, greaterThan(hidden));
    expect(t.testTextInput.setClientArgs!['obscureText'], isTrue);
    expect(find.semantics.byValue('abc'), findsNothing);
    expect(find.semantics.byValue('\u200b' * 3), findsOne);
    await state.copySelection();
    await state.cutSelection();
    expect(clipboard, isEmpty);
    expect(state.text, 'abc');
    await show(false);
    expect(state.rectAtOffset(3)!.left, hidden);
    expect(state.selection, before);
  });

  testWidgets('遮蔽正文不允许复制剪切，只读允许复制但禁止剪切粘贴', (t) async {
    final state = await mount(t, const Input(value: 'abc', obscureText: true));
    state.selectAll();
    await state.copySelection();
    await state.cutSelection();
    expect(clipboard, isEmpty);
    expect(state.text, 'abc');
    await mount(t, const Input(value: 'abc', readOnly: true));
    state.selectAll();
    await state.copySelection();
    expect(clipboard, 'abc');
    await state.cutSelection();
    clipboard = '其他内容';
    await state.pasteText();
    expect(state.text, 'abc');
  });
}
