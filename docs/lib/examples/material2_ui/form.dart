import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Validate a registration before submitting.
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
      'name': [RequiredFormRule(message: 'Name required')],
    },
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        const M2FormItem(
          prop: 'name',
          label: 'Name',
          child: M2Input(
            placeholder: 'Your name',
            maxLength: 12,
            clearable: true,
          ),
        ),
        const M2FormItem(
          prop: 'seats',
          label: 'Seats',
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
                  child: 'Join',
                  onTap: (_) {
                    if (!form.submit()) return;
                    setState(
                      () => receipt =
                          "${model['name']} · Seats: ${model['seats']}",
                    );
                  },
                ),
                M2Button(
                  variant: .outline,
                  child: 'Reset',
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
          receipt == null ? 'Not sent' : 'Sent: $receipt',
          style: const .new(maxLines: 1, textOverflow: .ellipsis),
        ),
      ],
    ),
  );
}
