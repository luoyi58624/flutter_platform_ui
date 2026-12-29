import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Outlined, raised and selectable cards.
class const M2CardsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final plan = useState('Basic');

    return SizedBox(
      width: 282,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          for (final name in ['Basic', 'Studio'])
            M2Card(
              variant: plan.value == name ? .base : .outline,
              selected: plan.value == name,
              onTap: (_) => plan.value = name,
              style: const .new(padding: .all(16)),
              child: Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  Text(name),
                  Text(
                    plan.value == name ? 'Selected' : 'Choose',
                    style: .new(fontWeight: plan.value == name ? .w700 : .w400),
                  ),
                ],
              ),
            ),
          M2Button(
            type: .primary,
            child: 'Use ${plan.value}',
            onTap: (_) => M2Toast.show(context, '${plan.value} selected'),
          ),
        ],
      ),
    );
  }
}
