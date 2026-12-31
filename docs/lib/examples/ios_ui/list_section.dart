import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Edit a setting with a draft that is committed only after confirmation.
@Preview(name: 'Reminder settings', group: 'iOS', size: .new(640, 448))
Widget iosListSection() => const _Settings();

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosListSection()));
}

class _Settings extends HookWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final version = useState<CupertinoVersion?>(.ios26);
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
              child: CupertinoSegmentedControl<CupertinoVersion>(
                modelValue: version,
                onChanged: (next) {
                  if (next != null) {
                    Components.instance = CupertinoComponents(version: next);
                  }
                },
                items: const [
                  .new(value: .ios18, child: 'iOS 18'),
                  .new(value: .ios26, child: 'iOS 26'),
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
      final saved = await CupertinoAlertDialog.show(
        context,
        title: 'Alert time',
        content: CupertinoPicker<int>(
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

    return CupertinoListSection.insetGrouped(
      header: 'Reminders',
      footer: 'Changes apply to this trip only.',
      children: [
        CupertinoListTile(
          title: 'Alerts',
          trailing: CupertinoSwitch(
            modelValue: enabled,
            semanticLabel: 'Alerts',
          ),
        ),
        CupertinoListTile(
          title: 'Time',
          additionalInfo: '${hour.value} AM',
          disabled: !enabled.value,
          onTap: (_) => chooseTime(),
        ),
        const CupertinoListTile(title: 'Repeat', additionalInfo: 'Daily'),
      ],
    );
    // #endregion usage
  }
}
