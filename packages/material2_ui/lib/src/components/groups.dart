import 'package:core_widgets/base_widgets.dart' as base;

/// 单选、复选和标签的整组交互均由基础组处理，外观由各选项提供。
typedef M2RadioGroup<T> = base.RadioGroup<T>;

/// 复选组直接复用基础组的表单绑定和数量限制。
typedef M2CheckboxGroup<T> = base.CheckboxGroup<T>;

/// 标签选择和可关闭列表使用同一份基础模型。
typedef M2TagGroup<T> = base.TagGroup<T>;

/// Material 列表默认保留 16 的图文间距。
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
