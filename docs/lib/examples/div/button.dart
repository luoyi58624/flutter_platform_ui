import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useRef, useState;

/// Button surfaces.
@Preview(name: 'Button surfaces', group: 'Div', size: .new(640, 136))
Widget divButton() => const ButtonExample();

/// Compare three surfaces with identical bounds.
class ButtonExample extends HookWidget {
  const ButtonExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final feedback = useState('');
    final count = useRef(0);

    void click(String name) {
      count.value++;
      feedback.value = '${count.value}: $name';
    }

    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          Row(
            mainAxisSize: .min,
            spacing: 16,
            children: [
              for (final (label, style) in [
                ('Solid', _solid),
                ('Outline', _outlined),
                ('Text', _text),
              ])
                Flexible(
                  child: DivButton(
                    label: label,
                    style: style,
                    onPressed: () => click(label),
                  ),
                ),
            ],
          ),
          Div(
            style: const .new(
              height: 20,
              fontSize: 13,
              color: .new(0xFF475569),
              onDark: .new(color: .new(0xFFCBD5E1)),
            ),
            child: feedback.value,
          ),
        ],
      ),
    );
    // #endregion usage
  }

  // #region solid
  static final _solid = Style(
    cursor: SystemMouseCursors.click,
    width: 112,
    height: 44,
    alignment: .center,
    borderRadius: .circular(8),
    bgColor: const .new(0xFF2563EB),
    color: const .new(0xFFFFFFFF),
    onHover: const .new(bgColor: .new(0xFF1D4ED8)),
    onTap: const .new(bgColor: .new(0xFF1E40AF)),
    onFocusVisible: const .new(textDecorationLine: .underline),
  );
  // #endregion solid

  // #region outlined
  static final _outlined = Style(
    cursor: SystemMouseCursors.click,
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
  );
  // #endregion outlined

  // #region text
  static final _text = Style(
    cursor: SystemMouseCursors.click,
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
  );
  // #endregion text
}

// #region implementation
/// Route pointer, keyboard and accessibility actions to one callback.
class const DivButton({
  super.key,
  required final String label,
  required final Style style,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: style,
    event: .new(
      config: const .new(keyboardActivation: .button),
      onTap: (_) => onPressed(),
    ),
    semantics: .new(button: true, onTap: onPressed),
    child: label,
  );
}
// #endregion implementation
