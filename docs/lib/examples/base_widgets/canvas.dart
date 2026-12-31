import 'package:core_widgets/base_widgets.dart'
    show Button, Preview, PreviewController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' as flutter show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import '../cores/start.dart' show CoreExample;

/// Zoom, rotate and reset a paged canvas.
@flutter.Preview(
  name: 'Zoom, rotate and reset a paged canvas',
  group: 'Base widgets',
  size: .new(640, 332),
)
Widget baseCanvas() => const CoreExample(child: BaseCanvasExample());

/// Zoom, rotate and reset a paged canvas.
class const BaseCanvasExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final controller = useMemoized(PreviewController.new);
    useEffect(() => controller.dispose, [controller]);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        SizedBox(
          height: 172,
          child: Preview(
            controller: controller,
            itemCount: 3,
            itemBuilder: (_, i) => StudioPage(index: i),
          ),
        ),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            Button(onTap: (_) => controller.zoomTo(1.5), child: 'Zoom'),
            Button(onTap: (_) => controller.rotateBy(), child: 'Turn'),
            Button(onTap: (_) => controller.resetTransform(), child: 'Reset'),
            Button(
              onTap: (_) =>
                  controller.animateToPage((controller.index + 1) % 3),
              child: 'Next',
            ),
          ],
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Draw one page independently of the zoom and paging controls.
class const StudioPage({super.key, required final int index})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: .new(
        width: 174,
        height: 112,
        borderRadius: .circular(12),
        padding: const .all(14),
        alignment: .bottomLeft,
        bgColor: .new([0xff086457, 0xff285ac9, 0xff8c489a][index]),
        color: const .new(0xffffffff),
        fontSize: 20,
        fontWeight: .w700,
      ),
      child: 'Studio  0${index + 1}',
    ),
  );
}
// #endregion implementation
