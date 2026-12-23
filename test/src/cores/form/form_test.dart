import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: TestFrame(child: child),
  );
  Finder text(String value) => find.byWidgetPredicate((w) => w is ElView && w.child == value);

  testWidgets('独立使用：三个 token 按属性让位于实例，错误悬挂且退场不改变行高', (tester) async {
    Widget scene(String? error) => host(
      ElView(
        style: const ElStyle(
          vars: {
            ElForm.$itemStyle: ElStyle(margin: EdgeInsets.only(bottom: 19), width: 400),
            ElForm.$itemLabelStyle: ElStyle(width: 72, fontSize: 15),
            ElForm.$itemErrorStyle: ElStyle(color: Color(0xff123456), fontSize: 14, padding: EdgeInsets.only(top: 3)),
          },
        ),
        child: ElFormItem(
          label: '姓名',
          required: true,
          error: error,
          style: const ElStyle(width: 260),
          labelStyle: const ElStyle(fontSize: 16),
          errorStyle: const ElStyle(fontSize: 12),
          child: const TestBox(height: 32),
        ),
      ),
    );
    await tester.pumpWidget(scene('不能为空'));
    await tester.pumpAndSettle();
    final item = find.byType(ElFormItem);
    expect(tester.getSize(item), const Size(260, 51));
    final label = find.byWidgetPredicate((w) => w is ElView && w.child is Row);
    expect(tester.getSize(label).width, 72);
    expect(tester.getTopRight(text('姓名')).dx, tester.getTopRight(label).dx);
    expect(tester.widget<ElView>(label).style?.fontSize, 16);
    final errorStyle = tester.widget<ElView>(text('不能为空')).style!;
    expect(errorStyle.fontSize, 12);
    expect(errorStyle.color, const Color(0xff123456));
    final star = tester.widget<ElView>(text('*')).style!;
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
    final key = GlobalKey<ElFormState>();
    final data = <String, dynamic>{};
    const item = ElFormItem(
      prop: 'outer',
      label: '外层',
      child: ElFormItem(child: _Field()),
    );
    Widget scene(String suffix) => host(ElForm(key: key, model: data, labelSuffix: suffix, child: item));
    await tester.pumpWidget(scene('：'));
    final label = tester.widget<ElView>(text('外层：'));
    expect(key.currentState!.fields, isEmpty);
    key.currentState!.setField('other', 1);
    await tester.pump();
    expect(tester.widget(text('外层：')), same(label));
    await tester.pumpWidget(scene('!'));
    expect(text('外层!'), findsOneWidget);
  });

  testWidgets('字段换绑后撤销旧错误，后续写入和重置只跟随当前字段', (tester) async {
    final model = <String, dynamic>{'first': '', 'second': '原值'};
    final key = GlobalKey<ElFormState>();
    Widget scene(String prop) => host(
      ElForm(
        key: key,
        model: model,
        rules: const {
          'first': [ElRequiredFormRule(message: '缺少首项')],
        },
        child: ElFormItem(prop: prop, child: const _Field()),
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

  testWidgets('切换标签布局保留字段，外部错误优先，写回、校验与清错同步', (tester) async {
    final key = GlobalKey<ElFormState>();
    final data = <String, dynamic>{'name': ''};
    Widget scene(ElFormLabelPosition position, {String? error}) => host(
      ElForm(
        key: key,
        model: data,
        labelPosition: position,
        labelSuffix: '：',
        rules: const {
          'name': [ElRequiredFormRule(message: '请填写')],
        },
        child: ElFormItem(prop: 'name', label: '姓名', error: error, child: const _Field()),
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

class _Field extends ElModelValue<String> {
  const _Field();

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> with ElModelValueMixin<_Field, String>, ElFormModelValueMixin<_Field, String> {
  @override
  String get defaultValue => '';

  void change(String value) => setValue(value);

  @override
  Widget build(BuildContext context) => const TestBox(height: 32);
}
