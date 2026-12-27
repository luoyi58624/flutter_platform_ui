import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 每个示例独立记住自己的选项。只切换下方的内容，便于对比同一处样式。
class Picker extends StatefulWidget {
  const Picker(this.labels, this.builder, {super.key});

  final List<String> labels;
  final Widget Function(int index) builder;

  @override
  State<Picker> createState() => _PickerState();
}

class _PickerState extends State<Picker> {
  int index = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        Wrap(
          alignment: .center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, label) in widget.labels.indexed)
              Div(
                selected: index == i,
                style: .new(
                  fontSize: 13,
                  color: const .new(0xff28534c),
                  bgColor: const .new(0xffeaf1ef),
                  padding: const .symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  borderRadius: .circular(8),
                  onSelected: const .new(
                    color: .new(0xffffffff),
                    bgColor: .new(0xff087565),
                  ),
                  onTap: const .new(opacity: .7),
                ),
                semantics: .new(
                  button: true,
                  label: label,
                  selected: index == i,
                  onTap: () => setState(() => index = i),
                ),
                event: .new(
                  cursor: SystemMouseCursors.click,
                  config: const .new(keyboardActivation: .button),
                  onTap: (_) => setState(() => index = i),
                ),
                child: label,
              ),
          ],
        ),
        widget.builder(index),
      ],
    ),
  );
}
