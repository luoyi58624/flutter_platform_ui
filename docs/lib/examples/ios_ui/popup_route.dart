import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Return a number from a modal panel and a decision from a dialog.
@Preview(name: 'Custom modal routes', group: 'iOS', size: .new(402, 490))
Widget iosPopupRoute() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(child: Center(child: _Editor())),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosPopupRoute()));
}

enum _Decision { save, reset }

class _Editor extends HookWidget {
  const _Editor();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final quality = useState(80);
    final saved = useState(80);

    Future<void> edit() async {
      final result = await CupertinoModalPopupRoute.show<int>(
        context,
        barrierLabel: 'Cancel',
        insetPadding: const .all(12),
        builder: (_) => _Quality(initial: quality.value),
      );
      if (context.mounted && result != null) quality.value = result;
    }

    Future<void> finish() async {
      final result = await CupertinoDialogRoute.show<_Decision>(
        context,
        barrierLabel: 'Stay',
        builder: (dialog) => CupertinoAlertDialog(
          title: 'Finish editing?',
          content: 'Quality: ${quality.value}%',
          actions: [
            CupertinoDialogAction(
              child: 'Save',
              isDefaultAction: true,
              onPressed: () => Navigator.pop(dialog, _Decision.save),
            ),
            CupertinoDialogAction(
              child: 'Discard',
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(dialog, _Decision.reset),
            ),
            CupertinoDialogAction(
              child: 'Stay',
              onPressed: () => Navigator.pop(dialog),
            ),
          ],
        ),
      );
      if (!context.mounted) return;
      if (result == .save) saved.value = quality.value;
      if (result == .reset) quality.value = saved.value;
    }
    // #endregion usage

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        Div(
          style: const .new(fontSize: 26, fontWeight: .w600),
          child: '${quality.value}%',
        ),
        Div(child: 'Saved: ${saved.value}%'),
        Button(onTap: (_) => edit(), child: 'Quality'),
        Button(variant: .flat, onTap: (_) => finish(), child: 'Finish'),
      ],
    );
  }
}

class _Quality extends HookWidget {
  const _Quality({required this.initial});

  final int initial;

  @override
  Widget build(BuildContext context) {
    final value = useState(initial.toDouble());
    return CupertinoPopupSurface(
      child: Scroll(
        primary: false,
        spacing: 12,
        padding: const .all(18),
        children: [
          Div(
            style: const .new(
              fontSize: 17,
              fontWeight: .w600,
              textAlign: .center,
            ),
            child: '${value.value.round()}%',
          ),
          CupertinoSlider(modelValue: value, min: 10, max: 100, step: 5),
          Button(
            variant: .flat,
            onTap: (_) => Navigator.pop(context, value.value.round()),
            child: 'Apply',
          ),
        ],
      ),
    );
  }
}
