import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Try a color here, or use the color well to edit a draft.
@Preview(name: 'Ink colors', group: 'iOS', size: .new(396, 572))
Widget iosColorPicker() => const IosApp(initialRoute: '/', home: _Ink());

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosColorPicker()));
}

class _Ink extends HookWidget {
  const _Ink();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final color = useState<Color?>(const .new(0xff7841d9));
    final ink = color.value!;
    final sample = Color.alphaBlend(ink, Div.of(context).bgColor);
    return Scaffold(
      appBar: AppBar.buildToolbar(
        title: 'Ink',
        actions: [
          IosColorWell(
            modelValue: color,
            initialMode: .spectrum,
            labels: const .english(),
            semanticLabel: 'Ink color',
            cancelText: 'Cancel',
            confirmText: 'Done',
          ),
        ],
      ),
      body: Center(
        child: SizedBox(
          width: 428,
          height: double.infinity,
          child: Scroll(
            padding: const .fromLTRB(16, 10, 16, 24),
            spacing: 16,
            children: [
              Div(
                style: .new(
                  bgColor: sample,
                  color: sample.computeLuminance() > .18
                      ? const .new(0xff000000)
                      : const .new(0xffffffff),
                  borderRadius: .circular(18),
                  padding: const .symmetric(horizontal: 16, vertical: 12),
                ),
                child: Row(
                  mainAxisAlignment: .spaceBetween,
                  children: [
                    const Div(
                      style: .new(fontWeight: .w700, fontSize: 30),
                      child: 'Aa',
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: .scaleDown,
                        child: Div(
                          style: const .new(fontWeight: .w600, fontSize: 16),
                          child: ink.toHex().toUpperCase(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IosColorPicker(
                value: ink,
                labels: const .english(),
                onChanged: (next) => color.value = next,
              ),
            ],
          ),
        ),
      ),
    );
    // #endregion usage
  }
}
