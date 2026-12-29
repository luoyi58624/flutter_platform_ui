import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Compare three surfaces with identical bounds.
class ButtonExample extends StatefulWidget {
  const ButtonExample({super.key});

  @override
  State<ButtonExample> createState() => _ButtonExampleState();
}

class _ButtonExampleState extends State<ButtonExample> {
  String feedback = '';
  int count = 0;

  void click(String name) => setState(() {
    count++;
    feedback = '$count: $name';
  });

  @override
  Widget build(BuildContext context) {
    // #region solid
    final solid = Div(
      style: .new(
        width: 112,
        height: 44,
        alignment: .center,
        borderRadius: .circular(8),
        bgColor: const .new(0xFF2563EB),
        color: const .new(0xFFFFFFFF),
        onHover: const .new(bgColor: .new(0xFF1D4ED8)),
        onTap: const .new(bgColor: .new(0xFF1E40AF)),
        onFocusVisible: const .new(textDecorationLine: .underline),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        config: const .new(keyboardActivation: .button),
        onTap: (_) => click('Solid'),
      ),
      semantics: .new(button: true, onTap: () => click('Solid')),
      child: 'Solid',
    );
    // #endregion solid

    // #region outlined
    final outlined = Div(
      style: .new(
        width: 112,
        height: 44,
        alignment: .center,
        borderRadius: .circular(8),
        border: const .all(borderColor: .new(0xFF2563EB)),
        color: const .new(0xFF2563EB),
        onHover: const .new(bgColor: .new(0x142563EB)),
        onTap: const .new(bgColor: .new(0x302563EB)),
        onFocusVisible: const .new(textDecorationLine: .underline),
        onDark: const .new(
          border: .all(borderColor: .new(0xFF60A5FA)),
          color: .new(0xFF93C5FD),
        ),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        config: const .new(keyboardActivation: .button),
        onTap: (_) => click('Outline'),
      ),
      semantics: .new(button: true, onTap: () => click('Outline')),
      child: 'Outline',
    );
    // #endregion outlined

    // #region text
    final text = Div(
      style: .new(
        width: 112,
        height: 44,
        alignment: .center,
        color: const .new(0xFF2563EB),
        onHover: const .new(color: .new(0xFF1D4ED8)),
        onTap: const .new(color: .new(0xFF1E3A8A)),
        onFocusVisible: const .new(textDecorationLine: .underline),
        onDark: const .new(
          color: .new(0xFF93C5FD),
          onHover: .new(color: .new(0xFFBFDBFE)),
          onTap: .new(color: .new(0xFFEFF6FF)),
        ),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        config: const .new(keyboardActivation: .button),
        onTap: (_) => click('Text'),
      ),
      semantics: .new(button: true, onTap: () => click('Text')),
      child: 'Text',
    );
    // #endregion text

    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          Row(
            mainAxisSize: .min,
            spacing: 16,
            children: [
              for (final button in [solid, outlined, text])
                Flexible(child: button),
            ],
          ),
          Div(
            style: const .new(
              height: 20,
              fontSize: 13,
              color: .new(0xFF475569),
              onDark: .new(color: .new(0xFFCBD5E1)),
            ),
            child: feedback,
          ),
        ],
      ),
    );
  }
}
