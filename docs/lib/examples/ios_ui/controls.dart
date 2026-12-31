import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Switch the preset without resetting the sound settings.
@Preview(name: 'Sound settings', group: 'iOS', size: .new(640, 304))
Widget iosControls() => const IosControlsExample();

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(const App(child: IosControlsExample()));
}

/// Change the preset above the navigator and keep the same controls mounted.
class IosControlsExample extends HookWidget {
  const IosControlsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region version
    final version = useState<IosVersion?>(.ios26);
    return IosStartExample(
      version: version.value ?? .ios18,
      child: SizedBox(
        width: 310,
        child: Column(
          mainAxisSize: .min,
          spacing: 16,
          children: [
            IosSegmentedControl<IosVersion>(
              modelValue: version,
              onChanged: (next) {
                if (next != null) {
                  Components.instance = IosComponents(version: next);
                }
              },
              items: const [
                .new(value: .ios18, child: 'iOS 18'),
                .new(value: .ios26, child: 'iOS 26'),
              ],
            ),
            _SoundSettings(),
          ],
        ),
      ),
    );
    // #endregion version
  }
}

class _SoundSettings extends HookWidget {
  const _SoundSettings();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final enabled = useState(true);
    final volume = useState(60.0);
    final tone = useState<String?>('Bell');
    return Div(
      style: .new(
        padding: .symmetric(horizontal: 16, vertical: 10),
        borderRadius: .circular(20),
        bgColor: Div.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          Wrap(
            alignment: .spaceBetween,
            crossAxisAlignment: .center,
            children: [
              const Text('Sound', style: .new(fontWeight: .w600)),
              IosSwitch(modelValue: enabled, semanticLabel: 'Sound'),
            ],
          ),
          Wrap(
            alignment: .spaceBetween,
            crossAxisAlignment: .center,
            children: [
              const Text('Volume', style: .new(fontSize: 14)),
              Text('${volume.value.round()}%'),
            ],
          ),
          IosSlider(
            modelValue: volume,
            max: 100,
            step: 5,
            disabled: !enabled.value,
            valueLabelFormat: (value) => '${value.round()}%',
          ),
          const SizedBox(height: 8),
          IosSegmentedControl<String>(
            modelValue: tone,
            disabled: !enabled.value,
            items: const [
              .new(value: 'Chime', child: 'Chime'),
              .new(value: 'Bell', child: 'Bell'),
              .new(value: 'Echo', child: 'Echo'),
            ],
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
