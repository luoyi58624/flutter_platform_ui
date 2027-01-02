import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder text(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  testWidgets('基础字段只注册一次，必填标记与唯一错误槽使用 M2 错误色', (tester) async {
    final form = GlobalKey<FormState>();
    final model = <String, dynamic>{'attendance': null};
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Form(
            key: form,
            model: model,
            labelPosition: .top,
            rules: {
              'attendance': [RequiredFormRule(message: '请选择参与方式')],
            },
            child: FormItem(
              prop: 'attendance',
              label: '参与方式',
              child: RadioGroup<String>(
                child: Wrap(
                  children: [
                    Radio<String>(value: '线上', label: '线上'),
                    Radio<String>(value: '线下', label: '线下'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(form.currentState!.fields, {'attendance'});
    expect(form.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(text('请选择参与方式'), findsOneWidget);
    expect(text('*'), findsOneWidget);
    final errorStyle = tester.widget<Div>(text('请选择参与方式')).style!;
    expect(errorStyle.color, Color(0xffb00020));
    expect(errorStyle.fontSize, 12);
    expect(tester.widget<Div>(text('*')).style!.color, errorStyle.color);
    await tester.tap(text('线上'));
    await tester.pumpAndSettle();
    expect(model['attendance'], '线上');
    expect(form.currentState!.errorMessages, isEmpty);
    expect(text('请选择参与方式'), findsNothing);
    expect(form.currentState!.validate(), isTrue);
    await tester.pumpAndSettle();
    expect(text('请选择参与方式'), findsNothing);
  });

  testWidgets('提交首错跳过禁用的单选项；可清空的搜索框接收主焦点而不是清除按钮', (tester) async {
    final model = <String, dynamic>{'kind': null, 'city': 1};
    final kind = FocusNode();
    final city = FocusNode();
    addTearDown(kind.dispose);
    addTearDown(city.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Form(
            model: model,
            rules: {
              'kind': [const RequiredFormRule(message: '选择方式')],
              'city': [FormRule(message: '仅限苏州', validator: (_, value) => value == 2)],
            },
            child: Column(
              mainAxisSize: .min,
              children: [
                Builder(
                  builder: (context) => Button(child: '提交', onTap: (_) => Form.of(context).submit()),
                ),
                FormItem(
                  prop: 'kind',
                  child: RadioGroup<String>(
                    child: Row(
                      children: [
                        const Radio<String>(value: '线上', disabled: true, label: '线上'),
                        Radio<String>(value: '线下', focusNode: kind, label: '线下'),
                      ],
                    ),
                  ),
                ),
                FormItem(
                  prop: 'city',
                  child: Select<int>(
                    focusNode: city,
                    clearable: true,
                    searchable: true,
                    options: const [
                      SelectOption(value: 1, label: '杭州'),
                      SelectOption(value: 2, label: '苏州'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        direction: .rtl,
      ),
    );
    final form = tester.state<FormState>(find.byType(Form));
    bool visible() => DivElement.from(kind.context?.findRenderObject())!.focusVisible;
    await tester.tap(find.byType(Button));
    await tester.pumpAndSettle();
    expect(kind.hasPrimaryFocus, isTrue);
    expect(visible(), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(kind.hasPrimaryFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(kind.hasPrimaryFocus, isTrue);
    expect(visible(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(model['kind'], '线下');
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(city.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(model['city'], 1);
    expect(text('仅限苏州'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('配置订阅在常量子树里切换三种标签布局，保留字段、焦点与编辑状态', (tester) async {
    final form = GlobalKey<FormState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final model = <String, dynamic>{'reminder': true};
    final field = FormItem(
      prop: 'reminder',
      label: '提醒',
      child: Switch(focusNode: focus),
    );
    Widget page(FormLabelPosition position) => AndroidTestHost.build(
      SizedBox(
        width: 320,
        child: Form(key: form, model: model, labelPosition: position, labelWidth: 84, child: field),
      ),
    );
    await tester.pumpWidget(page(.top));
    focus.requestFocus();
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(Switch));
    for (final position in FormLabelPosition.values) {
      await tester.pumpWidget(page(position));
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(Switch)), same(state));
      expect(focus.hasPrimaryFocus, isTrue);
      expect(form.currentState!.fields, {'reminder'});
      final labels = find.ancestor(of: text('提醒'), matching: find.byType(Div));
      final label = tester.widgetList<Div>(labels).firstWhere((item) => item.style?.padding != null).style!;
      expect(label.padding, position == .top ? EdgeInsets.only(bottom: 8) : EdgeInsetsDirectional.only(end: 12));
    }
  });

  testWidgets('顶部标签对齐局部书写方向的起点，仍尊重自定义对齐', (tester) async {
    Widget page(TextDirection direction, {Style? labelStyle}) => AndroidTestHost.build(
      Directionality(
        textDirection: direction,
        child: SizedBox(
          width: 240,
          child: Form(
            model: {},
            labelPosition: .top,
            child: FormItem(
              label: '邮箱',
              style: .new(vars: {Tokens.formItem: FormItemThemeData(labelStyle: labelStyle)}),
              child: SizedBox(height: 44),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(.ltr));
    final bounds = tester.getRect(find.byType(FormItem));
    expect(tester.getRect(text('邮箱')).left, bounds.left);
    await tester.pumpWidget(page(.rtl));
    expect(tester.getRect(text('邮箱')).right, bounds.right);
    await tester.pumpWidget(page(.rtl, labelStyle: .new(alignment: .centerLeft)));
    expect(tester.getRect(text('邮箱')).left, bounds.left);
  });

  testWidgets('窄屏长错误占满预留后撑开下一项，标签和输入框不移位，清除后收回', (tester) async {
    const message = '请填写完整的联系邮箱地址，再次确认收件人与当前账户一致';
    const field = Key('field');
    const next = Key('next');
    Widget page(FormLabelPosition position, String? error) => AndroidTestHost.build(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: SizedBox(
          width: 260,
          height: 550,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              FormItem(
                label: '邮箱',
                labelPosition: position,
                labelWidth: 80,
                error: error,
                child: SizedBox(key: field, height: 48),
              ),
              SizedBox(key: next, height: 48),
            ],
          ),
        ),
      ),
      direction: .rtl,
    );
    for (final position in [FormLabelPosition.top, FormLabelPosition.right]) {
      await tester.pumpWidget(page(position, null));
      await tester.pumpAndSettle();
      final initial = tester.getRect(find.byKey(next));
      final input = tester.getRect(find.byKey(field));
      final label = tester.getRect(text('邮箱'));
      await tester.pumpWidget(page(position, message));
      await tester.pumpAndSettle();
      final error = tester.getRect(text(message));
      expect(error.height, greaterThan(24));
      expect(error.right, input.right);
      expect(error.top, input.bottom);
      expect(tester.getRect(find.byKey(next)).top, greaterThanOrEqualTo(error.bottom));
      expect(tester.getRect(find.byKey(field)), input);
      expect(tester.getRect(text('邮箱')), label);
      await tester.pumpWidget(page(position, ''));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(next)), initial);
    }
  });

  testWidgets('外部错误优先，紧凑主题和局部字号覆盖，不在 Form 内也能独立显示', (tester) async {
    Widget page(String? error) => AndroidTestHost.build(
      Div(
        style: .new(vars: {Tokens.input: AndroidInputThemeData(compact: true)}),
        child: SizedBox(
          width: 240,
          child: FormItem(
            label: '邮箱',
            required: true,
            error: error,
            style: .new(
              vars: {
                Tokens.formItem: FormItemThemeData(
                  labelStyle: .new(fontSize: 18),
                  errorStyle: .new(color: .new(0xff123456)),
                ),
              },
            ),
            child: SizedBox(height: 44),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page('服务器错误'));
    await tester.pumpAndSettle();
    final item = tester.widget<FormItem>(find.byType(FormItem));
    final local = item.style!.vars![Tokens.formItem] as FormItemThemeData;
    expect(tester.getSize(find.byType(FormItem)).height, 44 + 20);
    expect(local.labelStyle!.fontSize, 18);
    expect(tester.widget<Div>(text('服务器错误')).style!.color, Color(0xff123456));
    final height = tester.getSize(find.byType(FormItem)).height;
    await tester.pumpWidget(page(''));
    await tester.pumpAndSettle();
    expect(text('服务器错误'), findsNothing);
    expect(tester.getSize(find.byType(FormItem)).height, height);
  });
}
