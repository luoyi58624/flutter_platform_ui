import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Tiles and quick actions.
@Preview(
  name: 'Tiles and quick actions',
  group: 'Windows',
  size: .new(640, 378),
)
Widget winTiles() => const WinStartExample(child: WinTilesExample());

/// Arrange tiles and quick actions.
class WinTilesExample extends HookWidget {
  const WinTilesExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final page = useState('Desktop');

    return SizedBox(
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
                  onPressed: () => page.value = 'Calendar',
                ),
              ),
              .new(
                child: WinTileButton(
                  label: 'Mail',
                  child: const WinIcon(.message, size: 28),
                  onPressed: () => page.value = 'Mail',
                ),
              ),
            ],
          ),
          Text(page.value),
          const QuickSettings(),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Keep the quick actions independent of the selected tile.
class const QuickSettings({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final wifi = useState(true);
    final mute = useState(false);
    return SizedBox(
      height: 72,
      child: WinFlyoutSurface(
        child: WinUniformGrid(
          columns: 2,
          spacing: 4,
          children: [
            WinQuickAction(
              icon: .wifi,
              label: 'Wi-Fi',
              value: wifi.value,
              onPressed: () => wifi.value = !wifi.value,
            ),
            WinQuickAction(
              icon: .mute,
              label: 'Mute',
              value: mute.value,
              onPressed: () => mute.value = !mute.value,
            ),
          ],
        ),
      ),
    );
  }
}
// #endregion implementation
