import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show ThemeType;
import 'radio.dart' show RadioState;

/// 默认外观。自绘时保留调用方指定的尺寸和交互反馈。
class DefaultRadioState<T> extends RadioState<T> {
  @override
  Style get style {
    if (widget.style != null || widget.builder != null) return super.style;
    final primary = StyleContext(context).getVar<Color>(ThemeType.primary) ?? const Color(0xff409eff);
    return Style(
      minWidth: 32,
      minHeight: 32,
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      onSelected: .new(color: primary, fontWeight: .w500),
      onDisabled: const .new(opacity: .5, cursor: SystemMouseCursors.forbidden),
    ).merge(super.style);
  }

  @override
  Widget buildRadio(BuildContext context) {
    final view = Div.of(context);
    final primary = view.getVar<Color>(ThemeType.primary) ?? const Color(0xff409eff);
    final hover = !view.isDisabled && (view.hasHover || view.hasTap);
    final border = checked || hover ? primary : view.textStyle.color?.withValues(alpha: .42) ?? const Color(0xff909399);
    return Div(
      style: .new(
        width: 16,
        height: 16,
        alignment: .center,
        borderRadius: .circular(8),
        border: .all(borderWidth: checked ? 2 : 1.5, borderColor: border),
        outline: view.hasFocusVisible
            ? .new(outlineWidth: 2, outlineOffset: 2, outlineColor: primary)
            : hover
            ? .new(outlineWidth: 4, outlineColor: primary.withValues(alpha: view.hasTap ? .18 : .09))
            : null,
      ),
      child: checked
          ? Div(
              style: .new(width: 8, height: 8, borderRadius: .circular(4), bgColor: primary),
            )
          : null,
    );
  }
}
