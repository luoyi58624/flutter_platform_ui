import 'package:core_widgets/flutter_widgets.dart';

import '../../forms/checkbox/checkbox.dart' show CheckboxGroup, CheckboxGroupState;
import 'tag.dart';

/// 默认按复选框组筛选，选中值由分组统一管理。
class TagGroup<T> extends CheckboxGroup<T> {
  const TagGroup({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    required super.child,
  }) : children = const [],
       spacing = 0,
       runSpacing = 0,
       closable = false;

  /// 列表表示可见值，未绑定时初始展示全部标签。恢复值后按原顺序显示。
  const TagGroup.closable({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    required this.children,
    this.spacing = 8,
    this.runSpacing = 0,
  }) : closable = true,
       super(child: const _ClosableTags());

  /// 列表值是否表示仍可见的标签，而非选中项。
  final bool closable;

  /// 可关闭的普通标签，每项的 value 或 label 应唯一且类型为 T。
  final List<Tag> children;

  /// 关闭模式下同一行的标签间距。
  final double spacing;

  /// 关闭模式下的行间距。
  final double runSpacing;

  @override
  CheckboxGroupState<T> createState() => _TagGroupState<T>();
}

/// 沿用复选框组的值绑定、表单同步和数量限制。
class _TagGroupState<T> extends CheckboxGroupState<T> {
  @override
  List<T> get defaultValue => [for (final tag in (widget as TagGroup<T>).children) tag.value as T];
}

class _ClosableTags extends StatelessWidget {
  const _ClosableTags();

  @override
  Widget build(BuildContext context) {
    final scope = CheckboxGroup.of(context);
    final group = scope.widget as TagGroup;
    assert(group.children.every((tag) => !tag.isToggle), '可关闭分组请使用普通 Tag');
    // 键盘删除后只在本组内寻找接替焦点的关闭按钮，不遍历页面的其他控件。
    return Focus(
      canRequestFocus: false,
      includeSemantics: false,
      child: Wrap(
        spacing: group.spacing,
        runSpacing: group.runSpacing,
        children: [
          for (final tag in group.children)
            if (scope.hasElement(tag.value)) KeyedSubtree(key: ValueKey(tag.value), child: tag),
        ],
      ),
    );
  }
}
