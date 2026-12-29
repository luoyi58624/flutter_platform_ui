import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Edit an address and record a shortcut.
class const WinKeysExample({super.key}) extends StatefulWidget {
  @override
  State<WinKeysExample> createState() => _WinKeysExampleState();
}

class _WinKeysExampleState extends State<WinKeysExample> {
  String ip = '192.0.2.8';
  Shortcut? shortcut;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 270,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        WinIpAddressBox(
          value: ip,
          semanticLabel: 'IPv4',
          onChanged: (v) => setState(() => ip = v),
        ),
        Text('Address: $ip'),
        WinHotKeyBox(
          value: shortcut,
          semanticLabel: 'Shortcut',
          placeholder: 'Press a shortcut',
          onChanged: (v) => setState(() => shortcut = v),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final key in ['1', '2', '3'])
              WinKeycap(
                onPressed: () => setState(() => ip = '192.0.2.$key'),
                child: key,
              ),
          ],
        ),
      ],
    ),
  );
}
