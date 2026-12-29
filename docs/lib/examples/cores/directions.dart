import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Popup, PopupPlacement;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import 'start.dart' show CoreExample;

/// Compare placement and alignment.
@Preview(
  name: 'Compare placement and alignment',
  group: 'Popup',
  size: .new(640, 400),
)
Widget popupDirections() => const CoreExample(child: DirectionsExample());

/// Compare all anchor edges using the same panel.
class const DirectionsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final edge = useState<PopupPlacement>(.top);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        EdgePicker(value: edge.value, onChanged: (value) => edge.value = value),
        SizedBox(
          height: 112,
          child: Center(child: EdgePopup(placement: edge.value)),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Choose from every supported placement.
class const EdgePicker({
  super.key,
  required final PopupPlacement value,
  required final ValueChanged<PopupPlacement> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: .center,
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final item in PopupPlacement.values)
        Button(
          onTap: (_) => onChanged(item),
          style: .new(
            fontSize: 12,
            padding: const .symmetric(horizontal: 6, vertical: 5),
            borderRadius: .circular(6),
            bgColor: .new(item == value ? 0xff087565 : 0xffe2f4ee),
            color: .new(item == value ? 0xffffffff : 0xff08463a),
          ),
          child: item.name,
        ),
    ],
  );
}

/// Align the same popup to a new edge of its trigger.
class const EdgePopup({super.key, required final PopupPlacement placement})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Popup(
    triggers: const {.click},
    placement: placement,
    viewportPadding: const .all(6),
    transition: const .slide(distance: 5),
    builder: (panel) => Div(
      style: .new(
        padding: const .all(8),
        borderRadius: .circular(8),
        bgColor: const .new(0xff20334d),
        color: const .new(0xffffffff),
        fontSize: 12,
      ),
      event: .new(onTap: (_) => Popup.of(panel).close()),
      child: placement.name,
    ),
    child: const Div(
      style: .new(
        padding: .symmetric(horizontal: 14, vertical: 10),
        bgColor: .new(0xffd5e7ff),
        color: .new(0xff20334d),
      ),
      child: 'Open',
    ),
  );
}
// #endregion implementation
