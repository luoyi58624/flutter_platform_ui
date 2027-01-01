import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Drive two progress indicators from the same completion count.
@Preview(name: 'Transfer progress', group: 'iOS', size: .new(402, 384))
Widget iosProgress() => const IosApp(
  initialRoute: '/',
  home: Scaffold(body: Center(child: _Transfer())),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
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
    final ring = Div(
      semantics: .new(mergeDescendants: true, label: 'Transfer'),
      child: Progress.circle(
        value: current,
        max: 5,
        contentBuilder: (_, _) => Div(
          style: const .new(fontSize: 17, fontWeight: .w600),
          child: count,
        ),
        style: .new(width: 88, height: 88),
      ),
    );
    final line = Div(
      semantics: .new(mergeDescendants: true, label: 'Files'),
      child: Progress(value: current, max: 5, buffer: 4),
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
          IosStepper(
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
