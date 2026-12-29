import 'package:core_widgets/base_widgets.dart' show Button, Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Compose a short note and clear it.
class const BaseTextareaExample({super.key}) extends StatefulWidget {
  @override
  State<BaseTextareaExample> createState() => _BaseTextareaExampleState();
}

class _BaseTextareaExampleState extends State<BaseTextareaExample> {
  final note = ValueNotifier('First draft');
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 340,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Input.textarea(
          modelValue: note,
          placeholder: 'Write a note...',
          maxLength: 80,
          autosize: true,
          minLine: 2,
          maxLine: 4,
          style: .new(
            padding: const .all(12),
            borderRadius: .circular(10),
            bgColor: const .new(0xfff2f5fa),
            color: const .new(0xff263c5d),
            onFocus: const .new(border: .all(borderColor: .new(0xff285ac9))),
          ),
        ),
        Row(
          mainAxisAlignment: .spaceBetween,
          children: [
            ValueListenableBuilder(
              valueListenable: note,
              builder: (_, value, _) =>
                  Div(child: '${value.characters.length} / 80'),
            ),
            Button(onTap: (_) => note.value = '', child: 'Clear'),
          ],
        ),
      ],
    ),
  );
}
