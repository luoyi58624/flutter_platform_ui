import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: TestFrame(child: child),
  );
  Finder text(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  testWidgets('外观配置订阅者仅在标签配置变化时重建，不订阅普通字段写入', (tester) async {
    final key = GlobalKey<FormState>();
    final data = <String, dynamic>{};
    var builds = 0;
    final reader = Builder(
      builder: (context) {
        builds++;
        return Div(child: Form.configurationOf(context)!.widget.labelPosition.name);
      },
    );
    Widget scene(FormLabelPosition position) =>
        host(Form(key: key, model: data, labelPosition: position, child: reader));
    await tester.pumpWidget(scene(.top));
    expect(text('top'), findsOneWidget);
    expect(builds, 1);
    key.currentState!.setField('other', 1);
    await tester.pump();
    expect(builds, 1);
    await tester.pumpWidget(scene(.left));
    expect(text('left'), findsOneWidget);
    expect(builds, 2);
  });

  testWidgets('默认给错误预留空间；整行、标签、错误可独立替换且保留标签布局', (tester) async {
    final label = find.byWidgetPredicate((w) => w is Div && w.child is Row);
    await tester.pumpWidget(
      host(const FormItem(label: '姓名', required: true, error: '不能为空', child: TestBox(height: 32))),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(FormItem)).height, greaterThan(32));
    expect(tester.widget<Div>(label).style?.padding, isNotNull);
    final ink = tester.widget<Div>(text('不能为空')).style?.color;
    expect(ink, isNotNull);
    expect(tester.widget<Div>(text('*')).style?.color, ink);
    await tester.pumpWidget(
      host(
        const Div(
          style: .new(
            vars: {
              Tokens.formItem: FormItemThemeData(
                style: .new(margin: .only(bottom: 22)),
                labelStyle: .new(padding: .all(8)),
                errorStyle: .new(fontSize: 15),
              ),
            },
          ),
          child: FormItem(
            label: '姓名',
            labelWidth: 64,
            error: '不能为空',
            style: .new(
              vars: {Tokens.formItem: FormItemThemeData(labelStyle: .new(), errorStyle: .new())},
            ),
            child: TestBox(height: 32),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(FormItem)).height, 32);
    expect(tester.getSize(label).width, 64);
    expect(tester.widget<Div>(label).style?.padding, isNull);
    expect(tester.widget<Div>(text('不能为空')).style, const Style());
  });

  testWidgets('独立使用：直接设置整行、标签和错误样式，错误退场不改变行高', (tester) async {
    Widget scene(String? error) => host(
      FormItem(
        label: '姓名',
        labelWidth: 80,
        required: true,
        error: error,
        style: .new(
          width: 260,
          margin: EdgeInsets.only(bottom: 19),
          vars: {
            Tokens.formItem: FormItemThemeData(
              labelStyle: const Style(width: 72, fontSize: 16),
              errorStyle: const Style(color: Color(0xff123456), fontSize: 12, padding: EdgeInsets.only(top: 3)),
            ),
          },
        ),
        child: const TestBox(height: 32),
      ),
    );
    await tester.pumpWidget(scene('不能为空'));
    await tester.pumpAndSettle();
    final item = find.byType(FormItem);
    expect(tester.getSize(item), const Size(260, 51));
    final label = find.byWidgetPredicate((w) => w is Div && w.child is Row);
    expect(tester.getSize(label).width, 72);
    expect(tester.getTopRight(text('姓名')).dx, tester.getTopRight(label).dx);
    expect(tester.widget<Div>(label).style?.fontSize, 16);
    final errorStyle = tester.widget<Div>(text('不能为空')).style!;
    expect(errorStyle.fontSize, 12);
    expect(errorStyle.color, const Color(0xff123456));
    expect(errorStyle.padding, const EdgeInsets.only(top: 3));
    final star = tester.widget<Div>(text('*')).style!;
    expect(star.color, errorStyle.color);
    expect(star.padding, isNull);
    await tester.pumpWidget(scene(null));
    await tester.pump(const Duration(milliseconds: 100));
    expect(text('不能为空'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(text('不能为空'), findsNothing);
    expect(tester.getSize(item), const Size(260, 51));
  });

  testWidgets('配置变化刷新标签，其他字段写入不重建当前表单项，空 prop 隔离外层绑定', (tester) async {
    final key = GlobalKey<FormState>();
    final data = <String, dynamic>{};
    const item = FormItem(
      prop: 'outer',
      label: '外层',
      child: FormItem(child: _Field()),
    );
    Widget scene(String suffix) => host(Form(key: key, model: data, labelSuffix: suffix, child: item));
    await tester.pumpWidget(scene('：'));
    final label = tester.widget<Div>(text('外层：'));
    expect(key.currentState!.fields, isEmpty);
    key.currentState!.setField('other', 1);
    await tester.pump();
    expect(tester.widget(text('外层：')), same(label));
    await tester.pumpWidget(scene('!'));
    expect(text('外层!'), findsOneWidget);
  });

  testWidgets('字段换绑后撤销旧错误，后续写入和重置只跟随当前字段', (tester) async {
    final model = <String, dynamic>{'first': '', 'second': '原值'};
    final key = GlobalKey<FormState>();
    Widget scene(String prop) => host(
      Form(
        key: key,
        model: model,
        rules: const {
          'first': [RequiredFormRule(message: '缺少首项')],
        },
        child: FormItem(prop: prop, child: const _Field()),
      ),
    );
    await tester.pumpWidget(scene('first'));
    final form = key.currentState!;
    final field = tester.state<_FieldState>(find.byType(_Field));
    expect(form.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(text('缺少首项'), findsOneWidget);
    await tester.pumpWidget(scene('second'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_Field)), same(field));
    expect(form.fields, {'second'});
    expect(form.errorMessages, isEmpty);
    expect(text('缺少首项'), findsNothing);
    field.change('新值');
    await tester.pump();
    expect(model, {'first': '', 'second': '新值'});
    form.reset();
    await tester.pump();
    expect(model, {'first': '', 'second': '原值'});
    expect(form.validate(), isTrue);
  });

  testWidgets('仅用户修正报错字段时单次复验，外部赋值、重置和其他字段不触发', (tester) async {
    final key = GlobalKey<FormState>();
    final data = <String, dynamic>{'name': '', 'other': ''};
    var checks = 0;
    await tester.pumpWidget(
      host(
        Form(
          key: key,
          model: data,
          rules: {
            'name': [
              FormRule(
                message: '请填写',
                validator: (_, value) {
                  checks++;
                  return value != '';
                },
              ),
              RangeFormRule(min: 2, message: '太短'),
            ],
            'other': [RequiredFormRule(message: '其他错误')],
          },
          child: const Column(
            mainAxisSize: .min,
            children: [
              FormItem(prop: 'name', child: _Field()),
              FormItem(prop: 'other', child: _Field()),
            ],
          ),
        ),
      ),
    );
    final form = key.currentState!;
    final field = tester.state<_FieldState>(find.byType(_Field).first);
    field.change('a');
    expect(checks, 0);
    form.reset();
    await tester.pump();
    expect(form.validate(), isFalse);
    expect(checks, 1);
    expect(form.errorMessages['name'], '请填写');
    form.setField('name', 'x');
    await tester.pump();
    expect(checks, 1);
    field.change('y');
    expect(checks, 2);
    expect(form.errorMessages['name'], '太短');
    field.change('yx');
    await tester.pumpAndSettle();
    expect(checks, 3);
    expect(form.errorMessages, {'other': '其他错误'});
    field.change('');
    form.reset();
    await tester.pumpAndSettle();
    expect(checks, 3);
    expect(form.errorMessages, isEmpty);
  });

  testWidgets('切换标签布局保留字段，外部错误优先，写回、校验与清错同步', (tester) async {
    final key = GlobalKey<FormState>();
    final data = <String, dynamic>{'name': ''};
    Widget scene(FormLabelPosition position, {String? error}) => host(
      Form(
        key: key,
        model: data,
        labelPosition: position,
        labelSuffix: '：',
        rules: const {
          'name': [RequiredFormRule(message: '请填写')],
        },
        child: FormItem(prop: 'name', label: '姓名', error: error, child: const _Field()),
      ),
    );
    await tester.pumpWidget(scene(.right));
    final field = tester.state<_FieldState>(find.byType(_Field));
    final form = key.currentState!;
    expect(form.fields, {'name'});
    expect(text('姓名：'), findsOneWidget);
    expect(text('*'), findsOneWidget);
    expect(form.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(text('请填写'), findsOneWidget);
    await tester.pumpWidget(scene(.top, error: '服务器错误'));
    expect(tester.state(find.byType(_Field)), same(field));
    expect(text('服务器错误'), findsOneWidget);
    await tester.pumpWidget(scene(.top));
    expect(text('请填写'), findsOneWidget);
    field.change('已填');
    expect(data['name'], '已填');
    expect(form.validate(), isTrue);
    await tester.pumpAndSettle();
    expect(text('请填写'), findsNothing);
  });
}

class _Field extends ModelValue<String> {
  const _Field();

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> with ModelValueMixin<_Field, String>, FormModelValueMixin<_Field, String> {
  @override
  String get defaultValue => '';

  void change(String value) => setValue(value);

  @override
  Widget build(BuildContext context) => const TestBox(height: 32);
}
