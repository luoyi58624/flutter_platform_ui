import 'package:core_widgets/base_widgets.dart' as base;

import 'package:core_widgets/flutter_widgets.dart' show BuildContext;

import 'data/tag.dart';

/// 共用一个可选值，设 required 为 false 后允许再次点击清空。
class M2RadioGroup<T> extends base.RadioGroup<T> {
  const M2RadioGroup({super.key, super.value, super.modelValue, super.onChanged, super.required, required super.child});

  /// 在组内读取分组状态，事件回调只需写入时可传 listen: false。
  static base.RadioGroupScope of(BuildContext context, {bool listen = true}) =>
      base.RadioGroup.of(context, listen: listen);
}

/// 与表单共享多选值，min/max 限制用户操作，不截断外部传入的数据。
class M2CheckboxGroup<T> extends base.CheckboxGroup<T> {
  const M2CheckboxGroup({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    required super.child,
  });

  /// 在组内读取分组状态，事件回调只需写入时可传 listen: false。
  static base.CheckboxGroupScope of(BuildContext context, {bool listen = true}) =>
      base.CheckboxGroup.of(context, listen: listen);
}

/// 标签组。普通模式以选中项为值，可关闭模式以可见项为值。
class M2TagGroup<T> extends base.TagGroup<T> {
  const M2TagGroup({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    required super.child,
  });

  /// 关闭后保留原选项的顺序，外部恢复值即可重新展示。
  const M2TagGroup.closable({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    required List<M2Tag> children,
    super.spacing,
    super.runSpacing,
  }) : super.closable(children: children);
}

/// 统一列表行的间距和前缀宽度，不增加额外的滚动容器。
class M2ListGroup extends base.ListGroup {
  const M2ListGroup({
    super.key,
    required super.children,
    super.itemStyle,
    super.spacing = 16,
    super.leadingWidth,
    super.divider,
  });
}
