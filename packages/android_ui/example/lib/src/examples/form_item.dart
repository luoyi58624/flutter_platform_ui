import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 单独演示标签位置和错误槽；完整报名表见 FormExample。
class FormItemExample extends StatefulWidget {
  const FormItemExample({super.key});

  @override
  State<FormItemExample> createState() => _FormItemExampleState();
}

class _FormItemExampleState extends State<FormItemExample> {
  static final _handle = RegExp(r'^[a-z0-9-]+$');
  FormLabelPosition _position = .top;
  bool _compact = false;
  String? _error = '仅使用小写字母、数字或短横线';
  final _name = ValueNotifier('林小雨');
  final _username = ValueNotifier('lin yu');

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  void _validateHandle(String text) {
    final error = text.isEmpty
        ? '请填写账号'
        : _handle.hasMatch(text)
        ? null
        : '仅使用小写字母、数字或短横线';
    if (error != _error) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.textScalerOf(context).scale(14) * 3 + 24;
    return Div(
      style: .new(vars: {Tokens.input: AndroidInputThemeData(compact: _compact)}),
      child: MyCard(
        title: '个人资料',
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            ButtonGroup<FormLabelPosition>.single(
              block: true,
              mandatory: true,
              value: _position,
              onChanged: (position) => setState(() => _position = position),
              children: [
                .new(value: FormLabelPosition.top, label: '顶部'),
                .new(value: FormLabelPosition.left, label: '居左'),
                .new(value: FormLabelPosition.right, label: '居右'),
              ],
            ),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Div(child: '紧凑间距'),
                Switch(value: _compact, onChanged: (value) => setState(() => _compact = value)),
              ],
            ),
            SizedBox(height: 16),
            FormItem(
              label: '昵称',
              labelPosition: _position,
              labelWidth: width,
              child: Input(modelValue: _name, placeholder: '显示名称'),
            ),
            FormItem(
              label: '账号',
              labelPosition: _position,
              labelWidth: width,
              required: true,
              error: _error,
              child: Input(
                themeData: const AndroidInputThemeData(prefix: '@', clearable: true),
                modelValue: _username,
                placeholder: '例如 lin-yu',
                onChanged: _validateHandle,
              ),
            ),
            FormItem(
              label: '简介',
              labelPosition: _position,
              labelWidth: width,
              style: .new(margin: EdgeInsets.zero),
              child: Input.textarea(placeholder: '简单介绍自己（选填）', minLine: 2, maxLine: 4),
            ),
          ],
        ),
      ),
    );
  }
}
