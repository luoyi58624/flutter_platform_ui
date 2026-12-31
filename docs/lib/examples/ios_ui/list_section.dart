import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Edit a setting with a draft that is committed only after confirmation.
@Preview(name: 'Reminder settings', group: 'iOS', size: .new(640, 448))
Widget iosListSection() => const _Settings();

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosListSection()));
}

class _Settings extends HookWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final version = useState<IosVersion?>(.ios26);
    return IosStartExample(
      version: version.value ?? .ios18,
      child: SizedBox(
        width: 352,
        child: Column(
          mainAxisSize: .min,
          spacing: 14,
          children: [
            Padding(
              padding: const .symmetric(horizontal: 16),
              child: ButtonGroup<IosVersion?>.single(
                block: true,
                mandatory: true,
                modelValue: version,
                onChanged: (next) {
                  if (next != null) {
                    Components.instance = IosComponents(version: next);
                  }
                },
                children: const [
                  .new(value: IosVersion.ios18, label: 'iOS 18'),
                  .new(value: IosVersion.ios26, label: 'iOS 26'),
                ],
              ),
            ),
            _Reminders(),
          ],
        ),
      ),
    );
  }
}

class _Reminders extends HookWidget {
  const _Reminders();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final enabled = useState(true);
    final hour = useState(9);
    Future<void> chooseTime() async {
      var draft = hour.value;
      final saved = await IosAlertDialog.show(
        context,
        title: 'Alert time',
        content: IosPicker<int>(
          value: draft,
          semanticLabel: 'Hour',
          visibleItemCount: 3,
          items: [for (var i = 6; i <= 11; i++) .new(value: i, label: '$i AM')],
          onChanged: (value) => draft = value,
        ),
        cancelText: 'Cancel',
        confirmText: 'Save',
      );
      if (context.mounted && saved) hour.value = draft;
    }

    return IosListSection.insetGrouped(
      header: 'Reminders',
      footer: 'Changes apply to this trip only.',
      children: [
        IosListTile(
          title: 'Alerts',
          trailing: IosSwitch(modelValue: enabled, semanticLabel: 'Alerts'),
        ),
        IosListTile(
          title: 'Time',
          additionalInfo: '${hour.value} AM',
          disabled: !enabled.value,
          onTap: (_) => chooseTime(),
        ),
        const IosListTile(title: 'Repeat', additionalInfo: 'Daily'),
      ],
    );
    // #endregion usage
  }
}
