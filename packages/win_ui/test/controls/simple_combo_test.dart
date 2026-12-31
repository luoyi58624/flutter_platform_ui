import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  const choices = <SelectOption<String>>[
    .new(value: 'Arial'),
    .new(value: 'Calibri', disabled: true),
    .new(value: 'Cambria'),
    .new(value: 'Consolas'),
    .new(value: 'Georgia'),
  ];
  Finder row(String name) => find.byKey(ValueKey(name));

  testWidgets('常开组合框：手输保留前缀，上下键和点击接受候选并让编辑器全选；双击与 Enter 才提交', (t) async {
    var value = 'Arial';
    final done = <String>[];
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (context, set) => WinSimpleComboBox(
            value: value,
            options: choices,
            onChanged: (v) => set(() => value = v),
            onSubmitted: done.add,
            autofocus: true,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final edit = t.state<InputState>(find.byType(WinInput));
    expect(edit.focused, isTrue);
    await t.sendKeyEvent(.arrowDown);
    await t.pumpAndSettle();
    expect(value, 'Cambria');
    expect(edit.selection, const TextSelection(baseOffset: 0, extentOffset: 7));
    t.testTextInput.enterText('con');
    await t.pumpAndSettle();
    expect(t.widget<Div>(row('Consolas')).selected, isTrue);
    expect(value, 'con');
    await t.tap(row('Consolas'));
    await t.pumpAndSettle();
    expect(value, 'Consolas');
    expect(edit.focused, isTrue);
    expect(edit.selection, const TextSelection(baseOffset: 0, extentOffset: 8));
    expect(done, isEmpty);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(done, ['Consolas']);
    await t.tap(row('Arial'), kind: .mouse);
    await t.pump(const .new(milliseconds: 80));
    expect(done, ['Consolas']);
    final second = await t.startGesture(t.getCenter(row('Arial')), kind: .mouse);
    expect(done, ['Consolas', 'Arial']);
    await second.up();
    await t.pumpAndSettle();
    expect(done, ['Consolas', 'Arial']);
  });

  testWidgets('外部定位和禁用值不会自动提交，窄屏大字和极矮视口仍可挂载', (t) async {
    var count = 0;
    final options = List<SelectOption<String>>.generate(200, (i) => .new(value: '候选$i'));
    Widget frame(double h, bool disabled) => WinStage.build(
      SizedBox(
        height: h,
        child: WinSimpleComboBox(options: options, value: '候选198', onChanged: disabled ? null : (v) => count++),
      ),
      width: 134,
      scale: 1.8,
      dark: true,
    );
    await t.pumpWidget(frame(132, false));
    await t.pumpAndSettle();
    expect(row('候选198').hitTestable(), findsOne);
    await t.pumpWidget(frame(132, true));
    await t.pumpAndSettle();
    await t.tap(row('候选198'));
    await t.pumpWidget(frame(18, true));
    await t.pumpAndSettle();
    expect(count, 0);
    expect(t.takeException(), isNull);
  });
}
