import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep the live example, its commands and their result together on narrow screens.
class const DemoPanel({
  super.key,
  required final Widget child,
  required final Map<String, VoidCallback?> commands,
  final String? status,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 510,
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        child,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in commands.entries)
              Button(
                disabled: entry.value == null,
                style: .new(
                  // Keep short commands together in the narrow documentation preview.
                  minWidth: 0,
                  minHeight: 30,
                  padding: const .symmetric(horizontal: 8, vertical: 4),
                  borderRadius: .circular(7),
                  fontSize: 13,
                  fontWeight: .w600,
                  bgColor: const .new(0xffe2f5f0),
                  color: const .new(0xff075c52),
                  onTap: const .new(opacity: .65),
                  onDisabled: const .new(opacity: .4),
                ),
                onTap: (_) => entry.value?.call(),
                child: entry.key,
              ),
          ],
        ),
        if (status != null)
          Div(
            style: const .new(fontSize: 13, color: .new(0xff506079)),
            child: status,
          ),
      ],
    ),
  );
}
