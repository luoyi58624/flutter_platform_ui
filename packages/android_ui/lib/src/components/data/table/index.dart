import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple.dart';
import '../../basic/icon/index.dart';
import '../../basic/icon_button/index.dart';
import '../../form/checkbox/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 数据表。数据、排序、选择、编辑槽位和虚拟滚动均由基础 Table 管理。
class const AndroidTable({
  super.key,

  /// 长期持有的基础控制器，卸载视图之后再释放。
  required final TableController controller,

  /// 整表高度；省略时沿用基础表格的自然高度与父约束。
  final double? height,

  /// 基础用户交互事件，不拦截或重复派发。
  final TableEvent event = const TableEvent(),

  /// 共享主题后的局部结构面外观。
  final TableThemeData? themeData,

  /// 在完整 M2 预设上 copyWith，例如开启斑马纹或固定列投影，不丢失其他默认值。
  final TableStyle Function(TableStyle defaults)? styleBuilder,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final defaults = styleFor(context, height: height, themeData: themeData);
    final style = styleBuilder?.call(defaults) ?? defaults;
    final icons = ComponentProvider.of(context).icons;
    final hit = style.controlHitSize;
    final checkboxStyle = Style(width: hit, height: hit, minWidth: hit, minHeight: hit);
    // 默认和表外复选框使用同一套三态字形。仅显式换肤或使用其他图标集时替换标记。
    final customMarker =
        icons is! AndroidPlatformIcons ||
        style.selection != defaults.selection ||
        style.selectionActive != defaults.selectionActive;
    return Table(
      controller: controller,
      event: event,
      style: style,
      checkboxBuilder: (box) => AndroidCheckbox<bool>.toggle(
        controlled: true,
        value: box.value,
        indeterminate: box.indeterminate,
        disabled: box.disabled,
        semanticLabel: box.semanticLabel,
        event: box.event,
        onChanged: box.onChanged,
        style: checkboxStyle,
        markerBuilder: customMarker ? box.builder : null,
      ),
      expandButtonBuilder: (button) => AndroidIconButton(
        icon: button.child!,
        disabled: button.disabled,
        expanded: button.expanded,
        semanticLabel: button.semanticLabel,
        event: button.event,
        style: style.expand,
      ),
      sortHeaderBuilder: (header) =>
          header.withRipple(color: style.sortActive.iconColor ?? style.sortActive.color, opacity: .12),
      icons: (
        check: icons.check,
        remove: icons.remove,
        expand: icons.tableExpand,
        ascending: icons.sortAscending,
        descending: icons.sortDescending,
      ),
      unsortedIcon: icons is AndroidPlatformIcons ? Icons.unfold_more : null,
      labels: const (selectAll: '选择所有可选行', select: '选择行', details: '行详情', ascending: '升序', descending: '降序'),
    );
  }

  /// 在已安装配色的作用域中解析完整预设，可供基础 Table 或自定义组合复用。
  static TableStyle styleFor(BuildContext context, {double? height, TableThemeData? themeData}) =>
      _SkinTable.styleFor(context, height: height, themeData: themeData);
}
