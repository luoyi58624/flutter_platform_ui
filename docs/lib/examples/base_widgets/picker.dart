import 'package:core_widgets/base_widgets.dart' show Picker;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Link two columns and skip unavailable choices.
class const BasePickerExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final path = useState('UK / Bath');

    return SizedBox(
      width: 314,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Picker<String>(
            itemExtent: 38,
            visibleItemCount: 3,
            columnLabels: const ['Region', 'City'],
            options: const [
              .new(
                value: 'UK',
                children: [
                  .new(value: 'Bath'),
                  .new(value: 'York'),
                  .new(value: 'Ely', disabled: true),
                ],
              ),
              .new(
                value: 'US',
                children: [
                  .new(value: 'Boston'),
                  .new(value: 'Austin'),
                ],
              ),
            ],
            itemStyle: .new(
              borderRadius: .circular(8),
              onSelected: const .new(
                bgColor: .new(0xffdbf4e9),
                color: .new(0xff086457),
                fontWeight: .w600,
              ),
            ),
            onChanged: (v) => path.value = v.join(' / '),
          ),
          Div(child: path.value),
        ],
      ),
    );
  }
}
