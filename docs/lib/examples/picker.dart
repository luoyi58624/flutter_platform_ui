import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Change one setting while keeping the comparison in place.
class Picker extends HookWidget {
  const Picker(this.labels, this.builder, {super.key});

  final List<String> labels;
  final Widget Function(int index) builder;

  @override
  Widget build(BuildContext context) {
    final index = useState(0);

    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 18,
        children: [
          Wrap(
            alignment: .center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (i, label) in labels.indexed)
                Div(
                  selected: index.value == i,
                  style: .new(
                    fontSize: 13,
                    color: const .new(0xff28534c),
                    bgColor: const .new(0xffeaf1ef),
                    padding: const .symmetric(horizontal: 12, vertical: 8),
                    borderRadius: .circular(8),
                    cursor: SystemMouseCursors.click,
                    onSelected: const .new(
                      color: .new(0xffffffff),
                      bgColor: .new(0xff087565),
                    ),
                    onTap: const .new(opacity: .7),
                  ),
                  semantics: .new(
                    button: true,
                    label: label,
                    selected: index.value == i,
                    onTap: () => index.value = i,
                  ),
                  event: .new(
                    config: const .new(keyboardActivation: .button),
                    onTap: (_) => index.value = i,
                  ),
                  child: label,
                ),
            ],
          ),
          builder(index.value),
        ],
      ),
    );
  }
}
