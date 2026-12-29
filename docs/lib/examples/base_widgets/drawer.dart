import 'package:core_widgets/base_widgets.dart'
    show Button, Dialog, DialogActions, Drawer, Notice;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Choose from a bottom drawer and confirm.
class const BaseDrawerExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final folder = useState('Inbox');

    Future<void> move() async {
      final target = await Drawer.show<String>(
        context,
        placement: .down,
        style: const .new(
          height: 148,
          bgColor: .new(0xffffffff),
          color: .new(0xff173d39),
        ),
        child: Builder(
          builder: (sheet) => Column(
            mainAxisAlignment: .center,
            spacing: 16,
            children: [
              for (final title in ['Work', 'Home', 'Inbox'])
                Button(child: title, onTap: (_) => Navigator.pop(sheet, title)),
            ],
          ),
        ),
      );
      if (!context.mounted || target == null || target == folder.value) return;
      final ok = await Dialog.show<bool>(
        context,
        builder: (_) => DialogActions(
          onConfirm: () async {
            await Future<void>.delayed(const .new(milliseconds: 550));
            return true;
          },
          builder: (_, actions) => Center(
            child: Div(
              style: .new(
                bgColor: const .new(0xffecf7f4),
                color: const .new(0xff17453d),
                padding: const .all(20),
                borderRadius: .circular(14),
              ),
              child: Column(
                mainAxisSize: .min,
                spacing: 18,
                children: [
                  Div(child: 'Move to $target?'),
                  Wrap(
                    spacing: 26,
                    children: [
                      Button(
                        disabled: actions.busy,
                        onTap: (_) => actions.cancel(),
                        child: 'Cancel',
                      ),
                      Button(
                        disabled: actions.busy,
                        onTap: (_) => actions.confirm(),
                        child: actions.busy ? 'Saving...' : 'Move',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!context.mounted || ok != true) return;
      folder.value = target;
      Notice.show(
        context,
        builder: (_, notice) => Center(
          child: Button(
            style: .new(
              padding: const .all(14),
              borderRadius: .circular(10),
              color: const .new(0xffffffff),
              bgColor: const .new(0xff173d39),
            ),
            onTap: (_) => notice.close(),
            child: 'Moved to $target  x',
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        Div(child: 'Folder: ${folder.value}'),
        Button(
          onTap: (_) => move(),
          style: .new(
            padding: const .all(12),
            borderRadius: .circular(8),
            color: const .new(0xffffffff),
            bgColor: const .new(0xff087565),
          ),
          child: 'Move to...',
        ),
      ],
    );
  }
}
