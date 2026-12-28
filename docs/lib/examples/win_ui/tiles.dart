import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 磁贴和快捷操作。
class WinTilesExample extends StatefulWidget {
  const WinTilesExample({super.key});

  @override
  State<WinTilesExample> createState() => _WinTilesExampleState();
}

class _WinTilesExampleState extends State<WinTilesExample> {
  bool wifi = true;
  bool mute = false;
  String page = '未打开应用';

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
                label: '日历',
                child: const WinIcon(.calendar, size: 28),
                onPressed: () => setState(() => page = '日历'),
              ),
            ),
            .new(
              child: WinTileButton(
                label: '邮件',
                child: const WinIcon(.message, size: 28),
                onPressed: () => setState(() => page = '邮件'),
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
                WinQuickAction(icon: .wifi, label: '无线网络', value: wifi, onPressed: () => setState(() => wifi = !wifi)),
                WinQuickAction(icon: .mute, label: '静音', value: mute, onPressed: () => setState(() => mute = !mute)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
