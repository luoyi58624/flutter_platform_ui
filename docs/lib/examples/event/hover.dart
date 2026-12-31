import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Pointer tracking.
@Preview(name: 'Pointer tracking', group: 'EventEngin', size: .new(640, 166))
Widget eventHover() => const HoverExample();

/// Measure from the top left of the surface.
class HoverExample extends HookWidget {
  const HoverExample({super.key});

  @override
  Widget build(BuildContext context) {
    final point = useState<Offset?>(null);

    final p = point.value;
    return Center(
      child: Div(
        event: .new(
          onPointerEnter: (e) => point.value = e.localPosition,
          onPointerHover: (e) => point.value = e.localPosition,
          onPointerExit: (_) => point.value = null,
          onTap: (e) => point.value = e.localPosition,
        ),
        style: .new(
          width: 272,
          height: 118,
          cursor: SystemMouseCursors.precise,
          bgColor: const .new(0xffe5edff),
          color: const .new(0xff2b4779),
          borderRadius: .circular(14),
        ),
        child: SizedBox.expand(
          child: Stack(
            alignment: .center,
            children: [
              Div(
                child: p == null
                    ? 'Hover or tap'
                    : 'x  ${p.dx.round()}    y  ${p.dy.round()}',
              ),
              if (p != null)
                Positioned(
                  left: p.dx - 5,
                  top: p.dy - 5,
                  child: Div(
                    style: .new(
                      width: 10,
                      height: 10,
                      borderRadius: .circular(5),
                      bgColor: const .new(0xff4764d3),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
