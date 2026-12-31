import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../foundation/toggle/style.dart' show defaultToggleStyle;
import 'radio.dart' show RadioState;

/// 默认单选框的外观，不参与其他平台的绘制。
class DefaultRadioState<T> extends RadioState<T> {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    return widget.style == null && widget.builder == null ? defaultToggleStyle.merge(base) : base;
  }

  @override
  Widget buildContent(BuildContext context) {
    final label = widget.label;
    if (widget.style != null && label == null && widget.builder == null) return const SizedBox.shrink();
    final marker =
        widget.builder?.call(context) ??
        Div(
          style: (checked ? _checked : _unchecked).merge(
            widget.size == null
                ? null
                : .new(width: widget.size, height: widget.size, borderRadius: .circular(widget.size! / 2)),
          ),
        );
    return label == null
        ? marker
        : Row(
            mainAxisSize: .min,
            spacing: 8,
            children: [
              marker,
              Flexible(
                child: Div(style: widget.labelStyle, child: label),
              ),
            ],
          );
  }
}

const _unchecked = Style(
  width: 18,
  height: 18,
  borderRadius: .all(.circular(9)),
  border: .all(borderWidth: 1.5, borderColor: .new(0xff78869b)),
);

const _checked = Style(
  width: 18,
  height: 18,
  borderRadius: .all(.circular(9)),
  border: .all(borderWidth: 5, borderColor: .new(0xff2861dd)),
);
