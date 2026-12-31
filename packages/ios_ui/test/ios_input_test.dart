import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {CupertinoVersion version = .ios26, double width = 260, bool contrast = false}) =>
      WidgetsApp(
        color: const .new(0xffffffff),
        builder: (context, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(highContrast: contrast),
          child: ComponentProvider(
            components: CupertinoComponents(version: version),
            child: Center(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      );

  final clear = find.byWidgetPredicate((w) => w is Button && w.semanticLabel == '清除');

  testWidgets('搜索键提交，清除同步模型并保留编辑焦点；切换版本不重置查询', (tester) async {
    final model = ValueNotifier('');
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    final calls = <String>[];
    final submitted = <String>[];
    var cleared = 0;
    final field = CupertinoSearchTextField(
      modelValue: model,
      focusNode: focus,
      onChanged: calls.add,
      onSubmitted: submitted.add,
      onClear: () => cleared++,
    );
    final search = find.byType(CupertinoSearchTextField);
    final surface = find.byWidgetPredicate((w) => w is Div && w.focusNode == focus);
    final magnifier = find.byWidgetPredicate((w) => w is Div && w.child == field.prefix);
    await tester.pumpWidget(host(field, version: .ios18));
    final state = tester.state<InputState>(search);
    final firstLeft = tester.getTopLeft(magnifier).dx;
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(magnifier).dx, firstLeft);
    expect(tester.testTextInput.setClientArgs!['inputAction'], TextInputAction.search.toString());
    tester.testTextInput.enterText('杭州');
    await tester.pump();
    expect(model.value, '杭州');
    expect(clear, findsOneWidget);

    await tester.pumpWidget(host(field));
    expect(tester.state(search), same(state));
    expect(state.text, '杭州');
    expect(tester.renderObject<RenderDiv>(surface).committedResolvedStyle.box.backdropFilter, isNotNull);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(cleared, 1);
    expect(calls, ['杭州', '']);
    expect(clear, findsNothing);
    expect(model.value, isEmpty);
    expect(focus.hasPrimaryFocus, isTrue);
    tester.testTextInput.enterText('西湖');
    await tester.pump();
    await tester.testTextInput.receiveAction(.search);
    await tester.pumpAndSettle();
    expect(submitted, ['西湖']);
    await tester.pumpWidget(host(field, contrast: true));
    expect(tester.renderObject<RenderDiv>(surface).committedResolvedStyle.box.backdropFilter, isNull);
  });

  testWidgets('窄屏带附件的密码框遵循长度限制，只读和禁用不允许清除', (tester) async {
    final model = ValueNotifier('');
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    Widget field({bool readOnly = false, bool disabled = false}) => host(
      CupertinoTextField(
        modelValue: model,
        focusNode: focus,
        clearable: true,
        obscureText: true,
        maxLength: 4,
        prefix: 'PIN',
        suffix: 'Code',
        readOnly: readOnly,
        disabled: disabled,
      ),
      width: 128,
    );
    await tester.pumpWidget(field());
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.setClientArgs!['obscureText'], isTrue);
    tester.testTextInput.enterText('12345');
    await tester.pumpAndSettle();
    expect(model.value, '1234');
    expect(clear, findsOneWidget);
    await tester.pumpWidget(field(readOnly: true));
    expect(clear, findsNothing);
    await tester.pumpWidget(field(disabled: true));
    expect(clear, findsNothing);
    expect(model.value, '1234');
  });

  testWidgets('多行编辑器保留换行，父级更新初值时同步但不重建编辑器', (tester) async {
    final key = GlobalKey<InputState>();
    Widget field(String value) => host(CupertinoTextField.textarea(key: key, value: value, autosize: true, maxLine: 4));
    await tester.pumpWidget(field('A\nB'));
    final editor = key.currentState!;
    expect(editor.text, 'A\nB');
    await tester.pumpWidget(field('C\nD\nE'));
    expect(key.currentState, same(editor));
    expect(editor.text, 'C\nD\nE');
  });
}
