import 'package:core_widgets/cores.dart' show Div, Popup;
import 'package:core_widgets/flutter_widgets.dart';

/// Anchor the panel for clicks, hover and touch.
class const AnchorExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Popup(
    triggers: const {.click, .hover, .longPress},
    hoverIntent: const .new(openDelay: .new(milliseconds: 350)),
    dismissOn: const {.outsidePress, .escape},
    placement: .bottomStart,
    matchMinWidth: true,
    offset: const .new(0, 8),
    transition: const .slide(distance: 8),
    builder: (panel) => Div(
      style: .new(
        padding: const .all(12),
        borderRadius: .circular(8),
        bgColor: const .new(0xff173d39),
        color: const .new(0xffffffff),
      ),
      event: .new(onTap: (_) => Popup.of(panel).close()),
      child: 'Sat 09:30 - Close',
    ),
    child: Div(
      style: .new(
        padding: const .symmetric(horizontal: 18, vertical: 10),
        borderRadius: .circular(8),
        color: const .new(0xff075b50),
        bgColor: const .new(0xffdaf5ee),
      ),
      child: 'Departure',
    ),
  );
}
