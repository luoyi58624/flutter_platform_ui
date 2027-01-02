import 'package:flutter/services.dart';

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 活动报名表：计数、密码、动态校验、金额前后缀以及自增高备注。
class InputExample extends StatefulWidget {
  const InputExample({super.key});

  @override
  State<InputExample> createState() => _InputExampleState();
}

class _InputExampleState extends State<InputExample> {
  static final _cities = [
    for (final city in ['杭州', '上海', '成都', '青岛', '厦门', '北京', '大理', '广州']) SelectOption(value: city, label: city),
  ];
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  bool _emailError = true;
  final _password = ValueNotifier('12345678');
  final _contact = ValueNotifier('xiaolin@');
  final _budget = ValueNotifier('680');
  final _city = ValueNotifier<String?>('杭州');

  @override
  void dispose() {
    _password.dispose();
    _contact.dispose();
    _budget.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    return MyCard(
      title: '输入与搜索',
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          Div(child: '昵称'),
          Input(
            placeholder: '活动中显示的昵称',
            themeData: AndroidInputThemeData(clearable: true, showWordLimit: true),
            maxLength: 12,
          ),
          Divider(),
          Div(child: '密码'),
          Input(
            placeholder: '密码',
            modelValue: _password,
            obscureText: true,
            themeData: AndroidInputThemeData(clearable: true, showPassword: true),
          ),
          Divider(),
          Div(child: '联系邮箱'),
          FormItem(
            error: _emailError ? '请输入有效邮箱' : null,
            style: .new(
              vars: {
                Tokens.formItem: FormItemThemeData(
                  errorStyle: .new(padding: EdgeInsetsDirectional.only(start: 12, top: 4)),
                ),
              },
            ),
            child: Input(
              placeholder: '邮箱',
              modelValue: _contact,
              // 地址还没输入域名时，段尾的 @ 也要跟在用户名后面。前后缀仍随页面布局。
              style: .new(direction: .ltr, textAlign: Directionality.of(context) == .rtl ? .right : .left),
              themeData: AndroidInputThemeData(
                prefix: Icons.email,
                suffix: _emailError ? Icon(Icons.error, style: .new(iconColor: vars.error)) : null,
                error: _emailError,
              ),
              inputConfiguration: TextInputConfiguration(inputType: TextInputType.emailAddress, autocorrect: false),
              onChanged: (value) {
                final error = !_email.hasMatch(value);
                if (error != _emailError) setState(() => _emailError = error);
              },
            ),
          ),
          Divider(),
          Div(child: '活动预算'),
          Input(
            placeholder: '预算',
            modelValue: _budget,
            themeData: AndroidInputThemeData(prefix: '¥', suffix: '元'),
            inputConfiguration: TextInputConfiguration(inputType: TextInputType.numberWithOptions(decimal: true)),
            inputFormatters: [
              TextInputFormatter.withFunction((old, next) => RegExp(r'^\d*\.?\d*$').hasMatch(next.text) ? next : old),
            ],
          ),
          Divider(),
          Div(child: '目的地'),
          Select<String>(modelValue: _city, options: _cities),
          Divider(),
          Div(child: '搜索'),
          Select<String>(
            searchable: true,
            options: _cities,
            filter: (city, query) => city.text.startsWith(query),
            placeholder: '搜索城市',
            style: const .new(vars: {Tokens.input: AndroidInputThemeData(prefix: Icons.search)}),
          ),
          Divider(),
          Div(child: '报名编号 · 只读'),
          Input(
            value: 'EVT-2026-0318',
            readOnly: true,
            themeData: AndroidInputThemeData(filled: true, compact: true, prefix: Icons.receipt_long),
          ),
          Divider(),
          Div(child: '课前提问'),
          Input.textarea(
            placeholder: '想问讲师的问题（选填）',
            minLine: 2,
            maxLine: 5,
            maxLength: 120,
            themeData: AndroidInputThemeData(showWordLimit: true, clearable: true),
          ),
        ],
      ),
    );
  }
}
