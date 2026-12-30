import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 用一个模型接管五种字段，提交时统一校验，重置回最初的报名信息。
class FormExample extends StatefulWidget {
  const FormExample({super.key});
  @override
  State<FormExample> createState() => _FormExampleState();
}

class _FormExampleState extends State<FormExample> {
  final _model = <String, dynamic>{'name': '', 'attendance': null, 'topics': <String>[], 'reminder': true, 'notes': ''};
  final _receiptKey = GlobalKey();
  String? _receipt;

  void _submit(AndroidFormState form) {
    if (!form.submit()) return;
    FocusScope.of(context).unfocus();
    final name = (_model['name'] as String).trim();
    final topics = (_model['topics'] as List).join('、');
    final reminder = _model['reminder'] == true ? '已开启提醒' : '不接收提醒';
    setState(() => _receipt = '$name · ${_model['attendance']}参与\n$topics · $reminder');
    // 窄屏回执位于原视口之外，提交后直接露出实际保存的内容。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final receipt = _receiptKey.currentContext;
      if (mounted && receipt != null) Scroll.reveal(receipt, alignment: .9);
    });
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '活动报名',
    child: LayoutBuilder(
      builder: (context, constraints) {
        final labelWidth = MediaQuery.textScalerOf(context).scale(14) * 5 + 24;
        final horizontal = constraints.maxWidth - labelWidth >= 360;
        return AndroidForm(
          model: _model,
          labelPosition: horizontal ? .right : .top,
          labelWidth: labelWidth,
          rules: {
            'name': [RequiredFormRule(message: '请输入姓名')],
            'attendance': [RequiredFormRule(message: '请选择参与方式')],
            'topics': [RequiredFormRule(message: '请至少选择一个主题')],
          },
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              AndroidFormItem(
                prop: 'name',
                label: '姓名',
                child: AndroidInput(placeholder: '你的姓名', clearable: true, maxLength: 20),
              ),
              AndroidFormItem(
                prop: 'attendance',
                label: '参与方式',
                child: AndroidRadioGroup<String>(
                  child: Wrap(
                    spacing: 4,
                    children: [
                      AndroidRadio<String>(label: '线上'),
                      AndroidRadio<String>(label: '线下'),
                    ],
                  ),
                ),
              ),
              AndroidFormItem(
                prop: 'topics',
                label: '活动主题',
                child: AndroidCheckboxGroup<String>(
                  child: Wrap(
                    spacing: 4,
                    children: [
                      AndroidCheckbox<String>(label: '设计'),
                      AndroidCheckbox<String>(label: '开发'),
                      AndroidCheckbox<String>(label: '测试'),
                    ],
                  ),
                ),
              ),
              AndroidFormItem(
                prop: 'reminder',
                label: '活动提醒',
                child: const Div(
                  style: .new(alignment: .centerStart),
                  child: AndroidSwitch(),
                ),
              ),
              AndroidFormItem(
                prop: 'notes',
                label: '备注',
                child: AndroidInput.textarea(placeholder: '想问讲师的问题（选填）', minLine: 2, maxLine: 4),
              ),
              Builder(
                builder: (context) {
                  final form = AndroidForm.of(context);
                  return Padding(
                    padding: EdgeInsetsDirectional.only(start: horizontal ? labelWidth : 0),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AndroidButton(type: .primary, child: '提交', onTap: (_) => _submit(form)),
                        AndroidButton(
                          variant: .outline,
                          child: '重置',
                          onTap: (_) {
                            form.reset();
                            if (_receipt != null) setState(() => _receipt = null);
                          },
                        ),
                        AndroidButton(variant: .text, child: '清除错误', onTap: (_) => form.clearValidate()),
                      ],
                    ),
                  );
                },
              ),
              if (_receipt case final receipt?) ...[
                SizedBox(height: 20),
                AndroidDivider(),
                SizedBox(height: 12),
                Div(
                  style: Style(fontWeight: .w600),
                  child: '上次提交',
                ),
                SizedBox(height: 6),
                Div(
                  key: _receiptKey,
                  semantics: .new(properties: .new(liveRegion: true)),
                  child: Div(style: Style(lineHeight: 1.5), child: receipt),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
