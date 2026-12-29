import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Arrange tiles and quick actions.
class WinTilesExample extends StatefulWidget {
  const WinTilesExample({super.key});

  @override
  State<WinTilesExample> createState() => _WinTilesExampleState();
}

class _WinTilesExampleState extends State<WinTilesExample> {
  bool wifi = true;
  bool mute = false;
  String page = 'Desktop';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 336,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinTileGrid(
          columns: 4,
          items: [
            .new(
              child: WinTileButton(
                label: 'Calendar',
                child: const WinIcon(.calendar, size: 28),
                onPressed: () => setState(() => page = 'Calendar'),
              ),
            ),
            .new(
              child: WinTileButton(
                label: 'Mail',
                child: const WinIcon(.message, size: 28),
                onPressed: () => setState(() => page = 'Mail'),
              ),
            ),
          ],
        ),
        Text(page),
        SizedBox(
          height: 72,
          child: WinFlyoutSurface(
            child: WinUniformGrid(
              columns: 2,
              spacing: 4,
              children: [
                WinQuickAction(
                  icon: .wifi,
                  label: 'Wi-Fi',
                  value: wifi,
                  onPressed: () => setState(() => wifi = !wifi),
                ),
                WinQuickAction(
                  icon: .mute,
                  label: 'Mute',
                  value: mute,
                  onPressed: () => setState(() => mute = !mute),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
