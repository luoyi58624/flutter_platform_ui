import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 报名表的校验与提交。
class M2FormExample extends StatefulWidget {
  const M2FormExample({super.key});

  @override
  State<M2FormExample> createState() => _M2FormExampleState();
}

class _M2FormExampleState extends State<M2FormExample> {
  final model = <String, dynamic>{'name': '', 'seats': 1};
  String? receipt;

  @override
  Widget build(BuildContext context) => M2Form(
    model: model,
    labelPosition: .top,
    rules: const {
      'name': [RequiredFormRule(message: '请填写姓名')],
    },
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        const M2FormItem(
          prop: 'name',
          label: '姓名',
          child: M2Input(placeholder: '如何称呼你？', maxLength: 12, clearable: true),
        ),
        const M2FormItem(
          prop: 'seats',
          label: '座位数',
          child: M2InputNumber(min: 1, max: 6, precision: 0),
        ),
        Builder(
          builder: (context) {
            final form = M2Form.of(context);
            return Wrap(
              spacing: 8,
              children: [
                M2Button(
                  type: .primary,
                  child: '报名',
                  onTap: (_) {
                    if (!form.submit()) return;
                    setState(
                      () => receipt = "${model['name']} · ${model['seats']} 位",
                    );
                  },
                ),
                M2Button(
                  variant: .outline,
                  child: '重置',
                  onTap: (_) {
                    form.reset();
                    setState(() => receipt = null);
                  },
                ),
              ],
            );
          },
        ),
        Text(
          receipt == null ? '尚未提交' : '上次报名：$receipt',
          style: const .new(maxLines: 1, textOverflow: .ellipsis),
        ),
      ],
    ),
  );
}
