import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Popup, PopupPlacement;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Compare all anchor edges using the same panel.
class const DirectionsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final edge = useState<PopupPlacement>(.top);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        Wrap(
          alignment: .center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in PopupPlacement.values)
              Button(
                onTap: (_) => edge.value = item,
                style: .new(
                  fontSize: 12,
                  padding: const .symmetric(horizontal: 6, vertical: 5),
                  borderRadius: .circular(6),
                  bgColor: .new(item == edge.value ? 0xff087565 : 0xffe2f4ee),
                  color: .new(item == edge.value ? 0xffffffff : 0xff08463a),
                ),
                child: item.name,
              ),
          ],
        ),
        SizedBox(
          height: 112,
          child: Center(
            child: Popup(
              triggers: const {.click},
              placement: edge.value,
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
                child: edge.value.name,
              ),
              child: const Div(
                style: .new(
                  padding: .symmetric(horizontal: 14, vertical: 10),
                  bgColor: .new(0xffd5e7ff),
                  color: .new(0xff20334d),
                ),
                child: 'Open',
              ),
            ),
          ),
        ),
      ],
    );
  }
}
