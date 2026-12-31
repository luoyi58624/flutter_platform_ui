import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/src/examples/form.dart';
import 'package:m2_example/src/examples/form_item.dart';
import 'package:m2_example/src/examples/input.dart';
import 'package:m2_example/src/examples/input_number.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  // 保留同一个 State，在已输入、报错和提交之后重新分配宽度。
  Widget page(Widget child, {double width = 300}) {
    Components.instance = const AndroidComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (_, navigator) => Directionality(textDirection: .rtl, child: navigator!),
        home: Center(
          child: SizedBox(
            width: width,
            child: Scroll(children: [child]),
          ),
        ),
      ),
    );
  }

  Finder label(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);
  Future<void> press(WidgetTester tester, Finder f) async {
    await Scroll.reveal(tester.element(f));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(f));
    await tester.pumpAndSettle();
  }

  testWidgets('报名校验、修正、提交、重置', (tester) async {
    await tester.pumpWidget(page(const FormExample()));
    await tester.pumpAndSettle();
    final form = tester.state<AndroidFormState>(find.byType(AndroidForm));
    expect(form.fields, {'name', 'attendance', 'topics', 'reminder', 'notes'});
    await press(tester, label('提交'));
    expect(form.errorMessages.length, 3);
    await press(tester, find.byType(AndroidInput).first);
    tester.testTextInput.enterText('安然');
    await tester.pumpAndSettle();
    await press(tester, label('线上'));
    await press(tester, label('设计'));
    expect(form.errorMessages, isEmpty);
    await press(tester, find.byType(AndroidInput).first);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '安琪',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 1, end: 2),
      ),
    );
    await tester.pump();
    expect(form.formData['name'], '安然');
    await press(tester, label('提交'));
    expect(label('上次提交'), findsOneWidget);
    expect(form.formData['name'], '安琪');
    expect(find.byWidgetPredicate((w) => w is Div && w.child.toString().startsWith('安琪 · ')), findsOneWidget);
    await tester.pumpWidget(page(const FormExample(), width: 760));
    await tester.pumpAndSettle();
    await press(tester, label('重置'));
    expect(form.formData, {'name': '', 'attendance': null, 'topics': [], 'reminder': true, 'notes': ''});
    expect(label('上次提交'), findsNothing);
  });
  testWidgets('窄屏表单自动显露输入、选项组的错误和最后的回执', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 460);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(page(const FormExample()));
    await tester.pumpAndSettle();
    final name = find.byType(AndroidInput).first;
    await press(tester, label('提交'));
    expect(tester.state<InputState>(name).focused, isTrue);
    expect(name.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(label('请输入姓名')).dy, lessThan(460));
    tester.testTextInput.enterText('安然');
    await tester.pumpAndSettle();
    await press(tester, label('提交'));
    expect(label('线上').hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(label('请选择参与方式')).dy, lessThan(460));
    await press(tester, label('线上'));
    await press(tester, label('设计'));
    await press(tester, label('提交'));
    final receipt = find.byWidgetPredicate((w) => w is Div && w.child.toString().startsWith('安然 · '));
    expect(tester.getTopLeft(receipt).dy, greaterThan(0));
    expect(tester.getBottomRight(receipt).dy, lessThan(460));
  });

  testWidgets('独立表单项位置和密度切换保留编辑与校验', (tester) async {
    await tester.pumpWidget(page(const FormItemExample()));
    await tester.pumpAndSettle();
    expect(find.byType(AndroidForm), findsNothing);
    final field = find.byType(AndroidInput).at(1);
    final old = tester.state(field);
    await press(tester, label('居右'));
    await press(tester, find.byType(AndroidSwitch));
    expect(tester.state(field), same(old));
    expect(label('仅使用小写字母、数字或短横线'), findsOneWidget);
    await press(tester, field);
    tester.testTextInput.enterText('lin-yu');
    await tester.pumpAndSettle();
    expect(label('仅使用小写字母、数字或短横线'), findsNothing);
    await press(tester, label('顶部'));
    expect(tester.state(field), same(old));
  });
  testWidgets('预算联动、调整宽度、清空和重置', (tester) async {
    await tester.pumpWidget(page(const InputNumberExample(), width: 760));
    await tester.pumpAndSettle();
    expect(label('合计 ¥105.00'), findsOneWidget);
    final increase = find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '增加');
    await tester.tap(increase.first);
    await tester.pumpAndSettle();
    expect(label('合计 ¥153.50'), findsOneWidget);
    await tester.pumpWidget(page(const InputNumberExample(), width: 326));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AndroidInputNumber).last);
    await tester.pump();
    tester.testTextInput.enterText('');
    await tester.pump();
    expect(label('合计 —'), findsOneWidget);
    await tester.tapAt(tester.getCenter(label('重置')));
    await tester.pumpAndSettle();
    expect(label('合计 ¥105.00'), findsOneWidget);
  });
  testWidgets('城市自定义触发器在软键盘搜索时提交当前项，无匹配时不覆盖原选择', (tester) async {
    await tester.pumpWidget(page(const InputExample(), width: 326));
    await tester.pumpAndSettle();
    final search = find.byWidgetPredicate((w) => w is AndroidInput && w.placeholder == '搜索城市');
    final state = tester.state<SelectState<String>>(find.byType(AndroidSelect<String>).last);
    await Scroll.reveal(tester.element(search));
    await tester.pumpAndSettle();
    for (final query in ['青', '不存在']) {
      await tester.tap(search);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText(query);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(state.value, '青岛');
      expect(state.isOpen, isFalse);
    }
  });

  testWidgets('邮箱校验与自定义搜索重新打开', (tester) async {
    await tester.pumpWidget(page(const InputExample(), width: 326));
    await tester.pumpAndSettle();
    Finder input(String hint) => find.byWidgetPredicate((w) => w is AndroidInput && w.placeholder == hint);
    await tester.tap(input('邮箱'));
    await tester.pump();
    // 页面是 RTL，地址草稿末尾的 @ 仍要位于用户名之后；输入法必须使用同一段落方向。
    final style = tester.testTextInput.log.lastWhere((call) => call.method == 'TextInput.setStyle').arguments as Map;
    expect(style['textDirectionIndex'], TextDirection.ltr.index);
    expect(style['textAlignIndex'], TextAlign.right.index);
    tester.testTextInput.enterText('demo@example.com');
    await tester.pumpAndSettle();
    expect(label('请输入有效邮箱'), findsNothing);
    final search = input('搜索城市');
    await Scroll.reveal(tester.element(search));
    await tester.pumpAndSettle();
    await tester.tap(search);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('厦');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('厦门')));
    await tester.pumpAndSettle();
    final state = tester.state<SelectState<String>>(find.byType(AndroidSelect<String>).last);
    expect(state.value, '厦门');
    await tester.tap(search);
    await tester.pumpAndSettle();
    state.close();
    await tester.pumpAndSettle();
    expect(state.value, '厦门');
    expect(tester.takeException(), isNull);
  });
}
