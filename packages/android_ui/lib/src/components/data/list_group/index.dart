import 'package:core_widgets/base_widgets.dart' as base show ListGroup;

part 'm2.dart';
part 'm3.dart';

/// 列表的图标与正文按组对齐。
class AndroidListGroup extends base.ListGroup {
  const AndroidListGroup({
    super.key,
    required super.children,
    super.itemStyle,
    super.spacing = _spacing,
    super.leadingWidth,
    super.divider,
  });
}
