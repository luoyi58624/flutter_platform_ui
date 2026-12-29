import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Zoom and pan a print preview.
class const WinZoomExample({super.key}) extends StatefulWidget {
  @override
  State<WinZoomExample> createState() => _WinZoomExampleState();
}

class _WinZoomExampleState extends State<WinZoomExample> {
  final zoom = GlobalKey<WinZoomViewState>();
  bool wide = false;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      WinSwitch(
        label: 'Landscape',
        value: wide,
        onChanged: (v) => setState(() => wide = v),
      ),
      SizedBox(
        height: 196,
        child: WinZoomView(
          key: zoom,
          contentSize: const .new(520, 360),
          child: Center(
            child: WinPagePreview(
              settings: .new(landscape: wide),
              height: 116,
              semanticLabel: 'Print preview',
            ),
          ),
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          WinButton(onTap: (_) => zoom.currentState!.zoomTo(2), child: '200%'),
          WinButton(
            onTap: (_) => zoom.currentState!.reset(),
            child: const Text('Fit'),
          ),
        ],
      ),
    ],
  );
}
