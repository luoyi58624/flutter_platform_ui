import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Zoom and pan a print preview.
@Preview(
  name: 'Zoom and pan a print preview',
  group: 'Windows',
  size: .new(640, 400),
)
Widget winZoom() => const WinStartExample(child: WinZoomExample());

/// Zoom and pan a print preview.
class const WinZoomExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final zoom = useMemoized(GlobalKey<WinZoomViewState>.new);
    final wide = useState(false);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        WinSwitch(
          label: 'Landscape',
          value: wide.value,
          onChanged: (v) => wide.value = v,
        ),
        SizedBox(
          height: 196,
          child: WinZoomView(
            key: zoom,
            contentSize: const .new(520, 360),
            child: Center(
              child: WinPagePreview(
                settings: .new(landscape: wide.value),
                height: 116,
                semanticLabel: 'Print preview',
              ),
            ),
          ),
        ),
        ZoomActions(zoom: zoom),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Drive the same viewport from external buttons.
class const ZoomActions({
  super.key,
  required final GlobalKey<WinZoomViewState> zoom,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      WinButton(onTap: (_) => zoom.currentState!.zoomTo(2), child: '200%'),
      WinButton(
        onTap: (_) => zoom.currentState!.reset(),
        child: const Text('Fit'),
      ),
    ],
  );
}
// #endregion implementation
