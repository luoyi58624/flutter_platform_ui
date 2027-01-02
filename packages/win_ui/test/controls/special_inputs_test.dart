import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  testWidgets('快捷键仅编辑持焦框，修饰键不单独提交，重复按键不重复保存，Tab 和 Alt+F4 透传', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final events = <Shortcut?>[];
    final passed = <LogicalKeyboardKey>[];
    Shortcut? value;
    await t.pumpWidget(
      WinStage.build(
        Focus(
          onKeyEvent: (_, e) {
            if (e is KeyDownEvent) passed.add(e.logicalKey);
            return .ignored;
          },
          child: Column(
            mainAxisSize: .min,
            children: [
              StatefulBuilder(
                builder: (context, set) => WinHotKeyBox(
                  focusNode: focus,
                  autofocus: true,
                  value: value,
                  onChanged: (next) => set(() {
                    value = next;
                    events.add(next);
                  }),
                ),
              ),
              Button(onTap: (_) {}, child: '下一项'),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    await t.sendKeyDownEvent(.controlLeft);
    await t.sendKeyDownEvent(.shiftLeft);
    await t.pump();
    expect(events, isEmpty);
    await t.sendKeyDownEvent(.keyK);
    await t.sendKeyRepeatEvent(.keyK);
    await t.sendKeyUpEvent(.keyK);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.sendKeyUpEvent(.controlLeft);
    await t.pumpAndSettle();
    expect(events.single!.label, 'Ctrl+Shift+K');
    expect(passed, isEmpty);
    await t.sendKeyEvent(.keyX);
    await t.pumpAndSettle();
    expect(value!.label, 'Ctrl+Alt+X');
    await t.sendKeyEvent(.f9);
    await t.pumpAndSettle();
    expect(value!.label, 'F9');
    await t.sendKeyEvent(.escape);
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(.f4);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
    expect(value!.label, 'F9');
    expect(passed, <LogicalKeyboardKey>[.f4]);
    await t.sendKeyEvent(.backspace);
    await t.pump();
    expect(value, isNull);
    await t.sendKeyEvent(.tab);
    await t.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    await t.sendKeyEvent(.keyM);
    expect(events, hasLength(4));
  });

  testWidgets('快捷键框自行持焦时也识别右侧修饰键，重复录入同一组合只上报一次', (t) async {
    final hits = <Shortcut?>[];
    Widget host(Shortcut? value) => WinStage.build(WinHotKeyBox(value: value, onChanged: hits.add));
    await t.pumpWidget(host(null));
    await t.tap(find.byType(WinHotKeyBox));
    await t.pumpAndSettle();
    Future<void> trigger() async {
      await t.sendKeyDownEvent(.controlRight);
      await t.sendKeyEvent(.keyL);
      await t.sendKeyUpEvent(.controlRight);
      await t.pumpAndSettle();
    }

    await trigger();
    expect(hits.single!.label, 'Ctrl+L');
    await t.pumpWidget(host(hits.single));
    await trigger();
    expect(hits, hasLength(1));
  });

  testWidgets('IP 地址分段输入，省略空段不移位，三位跳转，点号和退格跨段，255 上限', (t) async {
    var value = '';
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (context, set) =>
              WinIpAddressBox(value: value, onChanged: (v) => set(() => value = v), autofocus: true),
        ),
      ),
    );
    await t.pumpAndSettle();
    InputState part(int i) => t.state<InputState>(find.bySubtype<Input>().at(i));
    Future<void> type(String text) async {
      t.testTextInput.enterText(text);
      await t.pumpAndSettle();
    }

    expect(part(0).focused, isTrue);
    await type('192');
    expect(value, '192...');
    expect(part(1).focused, isTrue);
    await type('888');
    expect(part(1).text, isEmpty);
    await type('168');
    expect(part(2).focused, isTrue);
    await type('1');
    await t.sendKeyEvent(.period);
    await t.pumpAndSettle();
    expect(part(3).focused, isTrue);
    await t.sendKeyEvent(.backspace);
    await t.pumpAndSettle();
    expect(part(2).focused, isTrue);
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    await type('255');
    expect(value, '192.168.1.255');
    expect(WinIpAddressBox.isComplete(value), isTrue);
    expect(WinIpAddressBox.isComplete('192..0.1'), isFalse);
    expect(WinIpAddressBox.isComplete('256.0.1.2'), isFalse);
    await type('256');
    expect(value, '192.168.1.255');
  });

  testWidgets('整串粘贴一次提交，非法文字不改已有四段，外部更新、删除、禁用与 RTL 窄布局', (t) async {
    final calls = <String>[];
    final parts = find.bySubtype<Input>();
    List<String> text() => t.stateList<InputState>(parts).map((s) => s.text).toList();
    Widget frame(String value, {bool disabled = false}) => WinStage.build(
      WinIpAddressBox(value: value, onChanged: disabled ? null : calls.add, autofocus: true),
      rtl: true,
      width: 200,
      scale: 1.5,
    );
    await t.pumpWidget(frame('10.0.0.1'));
    await t.pumpAndSettle();
    expect(t.getCenter(parts.first).dx, lessThan(t.getCenter(parts.last).dx));
    t.state<InputState>(parts.first).selectAll();
    await t.pump();
    t.testTextInput.enterText('127.0.0.1');
    await t.pumpAndSettle();
    expect(calls, ['127.0.0.1']);
    expect(text(), ['10', '0', '0', '1'], reason: '父级未接受整串粘贴，四个输入框都应保留原值');
    await t.pumpWidget(frame(calls.single));
    await t.pumpAndSettle();
    expect(text(), ['127', '0', '0', '1']);
    expect(calls, ['127.0.0.1']);
    expect(t.state<InputState>(parts.last).focused, isTrue);
    t.testTextInput.enterText('999.1.2.3');
    await t.pumpAndSettle();
    expect(calls, hasLength(1));
    await t.pumpWidget(frame('172.16.0.5'));
    await t.pumpAndSettle();
    expect(text(), ['172', '16', '0', '5']);
    await t.pumpWidget(frame('', disabled: true));
    await t.pumpAndSettle();
    expect(text(), ['', '', '', '']);
    expect(calls, ['127.0.0.1'], reason: '外部替换四段不能回写中间地址');
    expect(t.stateList<InputState>(parts).every((s) => s.disabled && !s.focused), isTrue);
  });
}
