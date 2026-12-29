import 'package:core_widgets/cores.dart' show Div, Popup;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import 'start.dart' show CoreExample;

/// Anchor and dismiss.
@Preview(name: 'Anchor and dismiss', group: 'Popup', size: .new(640, 276))
Widget popupAnchor() => const CoreExample(child: AnchorExample());

/// Anchor the panel for clicks, hover and touch.
class const AnchorExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return Popup(
      triggers: const {.click, .hover, .longPress},
      hoverIntent: const .new(openDelay: .new(milliseconds: 350)),
      dismissOn: const {.outsidePress, .escape},
      placement: .bottomStart,
      matchMinWidth: true,
      offset: const .new(0, 8),
      transition: const .slide(distance: 8),
      builder: (_) => const SchedulePanel(text: 'Sat 09:30 - Close'),
      child: const PopupTrigger(label: 'Departure'),
    );
    // #endregion usage
  }
}

// #region implementation
/// Close the surrounding popup from its content.
class const SchedulePanel({super.key, required final String text})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      padding: const .all(12),
      borderRadius: .circular(8),
      bgColor: const .new(0xff173d39),
      color: const .new(0xffffffff),
    ),
    event: .new(onTap: (_) => Popup.of(context).close()),
    child: text,
  );
}

/// The trigger sets the minimum width of the panel.
class const PopupTrigger({super.key, required final String label})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 18, vertical: 10),
      borderRadius: .circular(8),
      color: const .new(0xff075b50),
      bgColor: const .new(0xffdaf5ee),
    ),
    child: label,
  );
}
// #endregion implementation
