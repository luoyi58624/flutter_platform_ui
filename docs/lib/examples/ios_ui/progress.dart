import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Drive two progress indicators from the same completion count.
@Preview(name: 'Transfer progress', group: 'iOS', size: .new(402, 384))
Widget iosProgress() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(child: Center(child: _Transfer())),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosProgress()));
}

class _Transfer extends HookWidget {
  const _Transfer();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final files = useState(3.0);
    final unknown = useState(false);
    final current = unknown.value ? null : files.value;
    final count = current == null ? '...' : '${current.toInt()}/5';
    final ring = CupertinoProgressView.circular(
      value: current,
      total: 5,
      diameter: 88,
      semanticLabel: 'Transfer',
      child: Div(
        style: const .new(fontSize: 17, fontWeight: .w600),
        child: count,
      ),
    );
    final line = CupertinoProgressView(
      value: current,
      total: 5,
      buffer: 4,
      semanticLabel: 'Files',
    );
    // #endregion usage
    return Padding(
      padding: const .symmetric(horizontal: 20),
      child: Column(
        mainAxisSize: .min,
        spacing: 20,
        children: [
          ring,
          line,
          CupertinoStepper(
            modelValue: files,
            max: 5,
            disabled: unknown.value,
            decreaseLabel: 'Remove',
            increaseLabel: 'Add',
          ),
          Button(
            onTap: (_) => unknown.value = !unknown.value,
            child: unknown.value ? 'Show count' : 'Estimate',
          ),
        ],
      ),
    );
  }
}
