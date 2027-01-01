import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('文本提交与错误回验、布尔项和数字项都接入表单模型，重置不重建编辑器', (tester) async {
    final fields = <String, dynamic>{'guest': '', 'optIn': false, 'adults': 1};
    final key = GlobalKey<FormState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Components.instance = const IosComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: IosApp(
          home: Center(
            child: SizedBox(
              width: 350,
              child: Form(
                key: key,
                model: fields,
                rules: const {
                  'guest': [RequiredFormRule(message: 'Name required')],
                },
                child: IosFormSection.insetGrouped(
                  header: 'Booking',
                  children: [
                    FormItem(
                      prop: 'guest',
                      label: 'Guest',
                      child: Input(focusNode: focus),
                    ),
                    const FormItem(
                      prop: 'optIn',
                      child: Checkbox.toggle(label: 'Alerts'),
                    ),
                    const FormItem(prop: 'adults', label: 'Adults', child: IosStepper(min: 1, max: 4)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final form = key.currentState!;
    final editor = tester.state<InputState>(find.byType(Input));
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
    await tester.tapAt(tester.getCenter(find.byType(IosStepper)).translate(22, 0));
    await tester.pumpAndSettle();
    expect(form.submit(), isTrue);
    expect(fields, {'guest': 'Ada', 'optIn': true, 'adults': 2.0});
    final press = await tester.startGesture(tester.getCenter(find.byType(IosStepper)).translate(22, 0));
    await tester.pump(const .new(milliseconds: 460));
    expect(fields['adults'], 3.0);
    form.reset();
    // 计时器可能先于依赖重建到达，不能把上一轮连发写回重置后的表单。
    await tester.pump(const .new(milliseconds: 200));
    await press.up();
    await tester.pumpAndSettle();
    expect(fields, {'guest': '', 'optIn': false, 'adults': 1});
    expect(tester.state(find.byType(Input)), same(editor));
    expect(editor.text, '');
    form.setField('guest', 'Lin');
    await tester.pumpAndSettle();
    expect(editor.text, 'Lin');
  });

  testWidgets('窄屏自动换行，选项组支持表单单选和多选', (tester) async {
    final data = <String, dynamic>{'plan': 'a', 'extras': <String>[]};
    const items = <Option>[.new(value: 'a', label: 'A'), .new(value: 'b', label: 'B')];
    Components.instance = const IosComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: IosApp(
          home: Center(
            child: SizedBox(
              width: 195,
              child: Form(
                model: data,
                child: IosFormSection(
                  children: [
                    FormItem(
                      prop: 'plan',
                      label: 'Plan',
                      child: RadioGroup<String>(
                        child: Column(
                          crossAxisAlignment: .stretch,
                          children: [
                            for (final item in items)
                              Radio(value: item.value, label: item.label, disabled: item.disabled ?? false),
                          ],
                        ),
                      ),
                    ),
                    FormItem(
                      prop: 'extras',
                      label: 'Extras',
                      child: CheckboxGroup<String>(
                        child: Column(
                          crossAxisAlignment: .stretch,
                          children: [
                            for (final item in items)
                              Checkbox(value: item.value, label: item.label, disabled: item.disabled ?? false),
                          ],
                        ),
                      ),
                    ),
                    FormItem(
                      label: 'Remarks',
                      child: Column(
                        crossAxisAlignment: .start,
                        mainAxisSize: .min,
                        children: [
                          Input(value: 'No'),
                          Div(child: 'Optional'),
                        ],
                      ),
                    ),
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
