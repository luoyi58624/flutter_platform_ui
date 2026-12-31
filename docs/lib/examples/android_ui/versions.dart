import 'package:android_ui/android_ui.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import 'start.dart' show AndroidStartExample;

void main() {
  Components.instance = const AndroidComponents(version: .m3);
  runApp(const App(child: AndroidVersionsExample()));
}

/// Edit the same focus session with either Android preset.
@Preview(name: 'Material 2 and 3', group: 'Material 3', size: .new(520, 488))
Widget androidVersions() => const AndroidVersionsExample();

/// Only replace the app preset, not the form or the navigator.
class AndroidVersionsExample extends HookWidget {
  const AndroidVersionsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final version = useState<AndroidVersion?>(.m3);
    return AndroidStartExample(
      version: version.value!,
      child: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: .min,
          spacing: 20,
          children: [
            ButtonGroup<AndroidVersion?>.single(
              modelValue: version,
              onChanged: (next) {
                if (next != null) {
                  Components.instance = AndroidComponents(version: next);
                }
              },
              mandatory: true,
              children: const [
                .new(value: AndroidVersion.m2, label: 'M2'),
                .new(value: AndroidVersion.m3, label: 'M3'),
              ],
            ),
            const _Session(),
          ],
        ),
      ),
    );
    // #endregion usage
  }
}

class _Session extends HookWidget {
  const _Session();

  @override
  Widget build(BuildContext context) {
    final task = useState('Reading');
    final minutes = useState(25.0);
    final sound = useState(true);
    return AndroidCard(
      child: Padding(
        padding: const .all(16),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            const Text('Focus', style: .new(fontSize: 22)),
            AndroidInput(
              modelValue: task,
              prefixIcon: Icons.bookmark_border,
              placeholder: 'Task name',
            ),
            Row(
              children: [
                const Expanded(child: Text('Play sound')),
                AndroidSwitch(modelValue: sound),
              ],
            ),
            Text('Duration: ${minutes.value.round()} min'),
            AndroidSlider<double>(
              modelValue: minutes,
              min: 5,
              max: 60,
              step: 5,
            ),
            Button(
              type: .primary,
              block: true,
              disabled: task.value.trim().isEmpty,
              child: 'Review',
              onTap: (_) => AndroidDialogConfirm.show(
                context,
                title: task.value,
                child:
                    '${minutes.value.round()} min · Sound ${sound.value ? 'on' : 'off'}',
                confirmText: 'Done',
                cancelText: null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
