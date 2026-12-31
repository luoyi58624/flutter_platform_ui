import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show TokenExt;
import 'radio.dart' show RadioState;

/// 默认单选框。点击区域与圆点大小独立，选中和悬停跟随主题色。
class DefaultRadioState<T> extends RadioState<T> {
  @override
  Style buildDefaultStyle() {
    final primary = StyleContext(context).primary;
    return Style(
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      onSelected: .new(color: primary, fontWeight: .w500),
      onDisabled: const .new(opacity: .5, cursor: SystemMouseCursors.forbidden),
    ).merge(super.buildDefaultStyle());
  }

  @override
  Widget buildRadio(BuildContext context) {
    final view = Div.of(context);
    final size = themeData.size!;
    final primary = view.primary;
    final hover = !view.isDisabled && (view.hasHover || view.hasTap);
    final border = checked || hover ? primary : (view.textStyle.color ?? view.textColor).withValues(alpha: .42);
    return Div(
      style: .new(
        width: size,
        height: size,
        alignment: .center,
        borderRadius: .circular(size / 2),
        border: .all(borderWidth: checked ? 2 : 1.5, borderColor: border),
        outline: view.hasFocusVisible
            ? .new(outlineWidth: 2, outlineOffset: 2, outlineColor: primary)
            : hover
            ? .new(outlineWidth: 4, outlineColor: primary.withValues(alpha: view.hasTap ? .18 : .09))
            : null,
      ),
      child: checked
          ? Div(
              style: .new(width: size / 2, height: size / 2, borderRadius: .circular(size / 4), bgColor: primary),
            )
          : null,
    );
  }
}
