import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show Components;
import 'checkbox.dart' show CheckboxState;

/// 默认复选框的外观，不参与其他平台的绘制。
class DefaultCheckboxState<T> extends CheckboxState<T> {
  @override
  Widget buildContent(BuildContext context) {
    final state = checkState;
    final marker =
        widget.builder?.call(context, state) ??
        Div(
          style: state == false ? _marker : _checked,
          child: switch (state) {
            false => null,
            true => Components.instance.icons.check,
            null => Components.instance.icons.remove,
          },
        );
    return label == null
        ? marker
        : Row(
            mainAxisSize: .min,
            spacing: 8,
            children: [
              marker,
              Flexible(child: Div(child: label)),
            ],
          );
  }
}

const _marker = Style(
  width: 18,
  height: 18,
  alignment: .center,
  borderRadius: .all(.circular(4)),
  border: .all(borderWidth: 1.5, borderColor: .new(0xff78869b)),
  iconSize: 14,
  iconColor: .new(0xffffffff),
);

/// 全选和半选共用底色，标记由控件按三态选择。
final _checked = _marker.copyWith(border: null, bgColor: const Color(0xff2861dd));
