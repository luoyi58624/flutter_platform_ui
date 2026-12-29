import 'package:core_widgets/base_widgets.dart' show Picker, PickerOption;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Link two columns and skip unavailable choices.
class const BasePickerExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final path = useState('UK / Bath');

    return SizedBox(
      width: 314,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          CityPicker(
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
            onChanged: (v) => path.value = v.join(' / '),
          ),
          Div(child: path.value),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Style the active entries of a linked region and city picker.
class const CityPicker({
  super.key,
  required final List<PickerOption<String>> options,
  required final ValueChanged<List<String>> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Picker<String>(
    itemExtent: 38,
    visibleItemCount: 3,
    columnLabels: const ['Region', 'City'],
    options: options,
    itemStyle: .new(
      borderRadius: .circular(8),
      onSelected: const .new(
        bgColor: .new(0xffdbf4e9),
        color: .new(0xff086457),
        fontWeight: .w600,
      ),
    ),
    onChanged: onChanged,
  );
}
// #endregion implementation
