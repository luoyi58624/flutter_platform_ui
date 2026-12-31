import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('文本提交与错误回验、布尔项和数字项都接入表单模型，重置不重建编辑器', (tester) async {
    final fields = <String, dynamic>{'guest': '', 'optIn': false, 'adults': 1};
    final key = GlobalKey<CupertinoFormState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Components.instance = const CupertinoComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 350,
              child: CupertinoForm(
                key: key,
                model: fields,
                rules: const {
                  'guest': [RequiredFormRule(message: 'Name required')],
                },
                child: CupertinoFormSection.insetGrouped(
                  header: 'Booking',
                  children: [
                    CupertinoTextFormFieldRow(prop: 'guest', prefix: 'Guest', focusNode: focus),
                    const CupertinoFormRow(
                      prop: 'optIn',
                      child: CupertinoCheckbox(label: 'Alerts'),
                    ),
                    const CupertinoFormRow(prop: 'adults', prefix: 'Adults', child: CupertinoStepper(min: 1, max: 4)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final form = key.currentState!;
    final editor = tester.state<InputState>(find.byType(CupertinoTextField));
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(label('Name required'), findsOneWidget);
    focus.requestFocus();
    await tester.pump();
    tester.testTextInput.enterText('Ada');
    await tester.pumpAndSettle();
    expect(label('Name required'), findsNothing);
    expect(fields['guest'], 'Ada');
    await tester.tap(label('Alerts'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(CupertinoStepper)).translate(22, 0));
    await tester.pumpAndSettle();
    expect(form.submit(), isTrue);
    expect(fields, {'guest': 'Ada', 'optIn': true, 'adults': 2.0});
    form.reset();
    await tester.pumpAndSettle();
    expect(fields, {'guest': '', 'optIn': false, 'adults': 1});
    expect(tester.state(find.byType(CupertinoTextField)), same(editor));
    expect(editor.text, '');
    form.setField('guest', 'Lin');
    await tester.pumpAndSettle();
    expect(editor.text, 'Lin');
  });

  testWidgets('窄屏自动换行，选项组支持表单单选和多选', (tester) async {
    final data = <String, dynamic>{'plan': 'a', 'extras': <String>[]};
    const items = <CupertinoChoice<String>>[.new(value: 'a', label: 'A'), .new(value: 'b', label: 'B')];
    Components.instance = const CupertinoComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 195,
              child: CupertinoForm(
                model: data,
                child: const CupertinoFormSection(
                  children: [
                    CupertinoFormRow(
                      prop: 'plan',
                      prefix: 'Plan',
                      child: CupertinoRadioGroup<String>(items: items),
                    ),
                    CupertinoFormRow(
                      prop: 'extras',
                      prefix: 'Extras',
                      child: CupertinoCheckboxGroup<String>(items: items),
                    ),
                    CupertinoTextFormFieldRow(prefix: 'Remarks', helper: 'Optional', value: 'No'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getTopLeft(label('Plan')).dy, lessThan(tester.getTopLeft(label('A').first).dy));
    await tester.tapAt(tester.getCenter(label('B').first));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(label('B').last));
    await tester.pumpAndSettle();
    expect(data, {
      'plan': 'b',
      'extras': ['b'],
    });
    expect(label('Optional'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
