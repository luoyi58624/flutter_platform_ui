import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show DesktopScrollbar, Div, NoScrollbar, Scroll;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep the scroll position when replacing the scrollbar.
class const ScrollBarsExample({super.key}) extends StatefulWidget {
  @override
  State<ScrollBarsExample> createState() => _ScrollBarsState();
}

class _ScrollBarsState extends State<ScrollBarsExample> {
  String mode = 'Always';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      Wrap(
        spacing: 6,
        children: [
          for (final label in ['Always', 'Static', 'Hide'])
            Button(
              style: .new(
                padding: const .symmetric(horizontal: 12, vertical: 8),
                borderRadius: .circular(8),
                bgColor: .new(label == mode ? 0xff087565 : 0xffeaf1ef),
                color: .new(label == mode ? 0xffffffff : 0xff28534c),
              ),
              onTap: (_) => setState(() => mode = label),
              child: label,
            ),
        ],
      ),
      SizedBox(
        height: 172,
        child: Scroll(
          scrollbar: mode == 'Hide'
              ? const NoScrollbar()
              : DesktopScrollbar(
                  alwaysVisible: true,
                  interactive: mode == 'Always',
                  thickness: 8,
                  activeThickness: 12,
                  thumbColor: const .new(0xff087565),
                  dragColor: const .new(0xff5541ac),
                  trackColor: const .new(0x19087565),
                ),
          children: [
            for (var i = 0; i < 24; i++)
              Div(
                style: .new(
                  height: 36,
                  padding: const .symmetric(horizontal: 12),
                  alignment: .centerLeft,
                  bgColor: .new(i.isEven ? 0xffeef6f4 : 0xfff7fbfa),
                  color: const .new(0xff214f48),
                ),
                child:
                    '${i.toString().padLeft(2, '0')}:00    ${i < 8 ? 'Night' : 'Day'}',
              ),
          ],
        ),
      ),
    ],
  );
}
