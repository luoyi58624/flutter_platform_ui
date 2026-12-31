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
    final theme = InputThemeData(compact: _compact);
    return MyCard(
      title: '个人资料',
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          AndroidButtonGroup<FormLabelPosition>.single(
            block: true,
            required: true,
            value: _position,
            onChanged: (position) => setState(() => _position = position!),
            items: [
              ButtonGroupItem(value: FormLabelPosition.top, child: '顶部'),
              ButtonGroupItem(value: FormLabelPosition.left, child: '居左'),
              ButtonGroupItem(value: FormLabelPosition.right, child: '居右'),
            ],
          ),
          SizedBox(height: 8),
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              Div(child: '紧凑间距'),
              AndroidSwitch(value: _compact, onChanged: (value) => setState(() => _compact = value)),
            ],
          ),
          SizedBox(height: 16),
          AndroidFormItem(
            label: '昵称',
            labelPosition: _position,
            labelWidth: width,
            compact: _compact,
            child: AndroidInput(value: '林小雨', placeholder: '显示名称', themeData: theme),
          ),
          AndroidFormItem(
            label: '账号',
            labelPosition: _position,
            labelWidth: width,
            compact: _compact,
            required: true,
            error: _error,
            child: AndroidInput(
              prefix: '@',
              value: 'lin yu',
              placeholder: '例如 lin-yu',
              clearable: true,
              themeData: theme,
              onChanged: _validateHandle,
            ),
          ),
          AndroidFormItem(
            label: '简介',
            labelPosition: _position,
            labelWidth: width,
            compact: _compact,
            style: .new(margin: EdgeInsets.zero),
            child: AndroidInput.textarea(placeholder: '简单介绍自己（选填）', minLine: 2, maxLine: 4, themeData: theme),
          ),
        ],
      ),
    );
  }
}
