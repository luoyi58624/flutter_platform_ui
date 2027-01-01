import 'package:core_widgets/base_widgets.dart' show Button, Watermark;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// A watermark over interactive content.
@Preview(
  name: 'A watermark over interactive content',
  group: 'Base widgets',
  size: .new(640, 252),
)
Widget baseWatermark() => const CoreExample(child: BaseWatermarkExample());

/// A watermark over interactive content.
class const BaseWatermarkExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final draft = useState(true);

    return Watermark(
      content: draft.value ? const ['SAMPLE', 'Internal'] : 'PUBLIC',
      rotate: draft.value ? -22 : 0,
      gap: const .new(32, 26),
      style: const .new(color: .new(0x30074270), fontSize: 13),
      child: DocumentPanel(
        child: Button(
          style: const .new(padding: .all(14), bgColor: .new(0xffffffff)),
          onTap: (_) => draft.value = !draft.value,
          child: draft.value ? 'Publish' : 'Back to draft',
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// A document surface that leaves the overlaid content interactive.
class const DocumentPanel({super.key, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      width: 342,
      height: 170,
      borderRadius: .circular(12),
      bgColor: const .new(0xffedf3fa),
      color: const .new(0xff23426a),
      alignment: .center,
    ),
    child: child,
  );
}
// #endregion implementation
