import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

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
                style: Style(
                  fontSize: 13,
                  color: const Color(0xff28534c),
                  bgColor: const Color(0xffeaf1ef),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  onSelected: const Style(
                    color: Color(0xffffffff),
                    bgColor: Color(0xff087565),
                  ),
                  onTap: const Style(opacity: .7),
                ),
                semantics: Semantics(
                  button: true,
                  label: label,
                  selected: index == i,
                  onTap: () => setState(() => index = i),
                ),
                event: Event(
                  cursor: SystemMouseCursors.click,
                  config: const EventConfig(keyboardActivation: .button),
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
