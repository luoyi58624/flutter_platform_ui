import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 文字链接。只报告激活事件，不自行打开浏览器；可选 [url] 仅供辅助功能说明目的地。
class const WinHyperlink(
  final String label, {
  super.key,
  required final VoidCallback? onPressed,
  final Widget? leading,
  final Uri? url,
  final FocusNode? focusNode,
  final Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final enabled = onPressed != null;
    void open() {
      if (context.mounted) (context.widget as WinHyperlink).onPressed?.call();
    }

    return Div(
      disabled: !enabled,
      focusNode: focusNode,
      event: !enabled ? null : Button.wrapEvent(onTap: (_) => open()),
      semantics: .new(
        container: true,
        label: label,
        link: true,
        linkUrl: url,
        enabled: enabled,
        onTap: enabled ? open : null,
      ),
      style: .new(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        padding: const .symmetric(vertical: 3),
        userSelect: .none,
        fontSize: skin.fluent ? 14 : 13,
        lineHeight: 1.4,
        color: skin.link,
        iconColor: skin.link,
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onHover: .new(color: skin.ink, iconColor: skin.ink),
        onTap: .new(color: skin.muted, iconColor: skin.muted),
        onDisabled: .new(color: skin.muted, iconColor: skin.muted),
        onFocusVisible: skin.focus,
      ).merge(style),
      child: ExcludeSemantics(
        child: leading == null
            ? Div(child: label)
            : Row(
                mainAxisSize: .min,
                children: [
                  leading!,
                  const SizedBox(width: 9),
                  Flexible(child: Div(child: label)),
                ],
              ),
      ),
    );
  }
}
