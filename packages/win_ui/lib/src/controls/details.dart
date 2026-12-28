import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show Table, TableController, TableHeaderCellScope;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart' show TableEvent;
import 'package:core_widgets/style.dart' as core show Border, BorderSide, Style, TableStyle;
import 'package:flutter/widgets.dart';

import 'command.dart';
import 'scroll_frame.dart';
import 'skin.dart';
import 'symbol.dart';

/// Windows 详细信息视图。排序、列宽、横纵虚拟视口和键盘定位由 [base.TableController] 统一管理。
///
/// 选中行通过控制器的 selectedRowKeys 标记；[highlightCurrent] 额外高亮键盘当前行。
/// 设置 \`headerCellBuilder: WinDetailsHeader.buildCell\` 可使用顶部居中的排序标记。
class const WinDetailsView({
  super.key,
  required final base.TableController controller,
  final TableEvent event = const TableEvent(),
  final double rowHeight = 22,
  final double headerHeight = 30,

  /// 表头和数据行之间的分隔线，跟随大字体撑开的实际表头高度。
  final BorderSide? headerDivider,
  final EdgeInsets cellPadding = const EdgeInsets.symmetric(horizontal: 7),
  final bool active = true,
  final bool highlightCurrent = true,
  final bool resizable = true,
  final core.TableStyle Function(core.TableStyle defaults)? styleBuilder,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final minRow = (scaler.scale(13) * 1.35).ceilToDouble() + 4;
    final selected = core.Style(
      bgColor: Color(skin.dark ? (active ? 0xff214865 : 0xff444444) : (active ? 0xffcce8ff : 0xffe5e5e5)),
      onHover: core.Style(bgColor: Color(skin.dark ? 0xff2d567a : 0xffb9dcfa)),
    );
    final line = core.BorderSide(borderColor: Color(skin.dark ? 0xff454545 : 0xffe5e5e5));
    final divider = headerDivider;
    final headerInk = Color(skin.dark ? 0xffe8e8e8 : 0xff4c607a);
    final config = core.TableStyle(
      gridLines: false,
      columnResizable: resizable,
      resizeHitSize: 5,
      rowHeight: math.max(rowHeight, minRow),
      headerHeight: math.max(headerHeight, minRow),
      minColumnWidth: 36,
      controlHitSize: 20,
      cellPadding: cellPadding,
      table: core.Style(
        bgColor: skin.paper,
        color: skin.ink,
        fontSize: 12,
        iconSize: 16,
        lineHeight: 1.35,
        cursor: SystemMouseCursors.basic,
      ),
      header: core.Style(
        options: skin.lines,
        color: headerInk,
        fontSize: 12,
        lineHeight: 1.3,
        bgColor: skin.paper,
        border: core.Border.only(
          borderBottom: divider == null
              ? line
              : divider.style == BorderStyle.none
              ? core.BorderSide.none
              : core.BorderSide(borderWidth: divider.width, borderColor: divider.color),
        ),
      ),
      headerCell: core.Style(
        options: skin.lines,
        border: core.Border.only(borderRight: line),
        onHover: core.Style(bgColor: Color(skin.dark ? 0xff353b42 : 0xffd9ebf9)),
      ),
      row: core.Style(
        // 单独对齐当前行底色，不移动行内文字或表格按逻辑行高分配的命中槽。
        options: const .new(snapDecoration: true, isAntiAlias: false),
        onHover: core.Style(bgColor: Color(skin.dark ? 0xff34414b : 0xffe5f3ff)),
        onSelected: selected,
      ),
      currentRow: selected,
      highlightCurrentRow: highlightCurrent,
      cell: const core.Style(maxLines: 1, textOverflow: .ellipsis, softWrap: false),
      sort: core.Style(width: 12, height: 10, alignment: .center, color: headerInk),
      sortActive: core.Style(color: headerInk),
      empty: core.Style(alignment: .center, color: skin.muted, fontSize: 13),
      fixedDividerColor: line.borderColor,
      fixedDividerWidth: skin.lineExtent(context),
      fixedColumnShadow: const [],
    );
    final style = styleBuilder?.call(config) ?? config;
    return WinScrollFrame(
      top: controller.showHeader ? style.headerHeight ?? headerHeight : 0,
      verticalStep: style.rowHeight,
      child: base.Table(
        controller: controller,
        immediateTap: true,
        event: event,
        style: style,
        icons: const (
          check: WinIcon(.check, size: 12),
          remove: WinIcon(.remove, size: 12),
          expand: WinIcon(.right, size: 10),
          ascending: WinIcon(.up, size: 10),
          descending: WinIcon(.down, size: 10),
        ),
        labels: const (selectAll: '选择所有项目', select: '选择', details: '详细信息', ascending: '升序', descending: '降序'),
      ),
    );
  }
}

/// 经典 Windows 表头。可在 [child] 放置两行资源读数，而不重写排序、列宽和读屏状态。
class const WinDetailsHeader({
  super.key,
  required final base.TableHeaderCellScope scope,
  final Widget? child,
  final Color? background,
  final bool alignEnd = false,

  /// 自定义的两行表头可把排序标记放在左上角，避开右对齐的大号读数。
  final AlignmentGeometry indicatorAlignment = Alignment.topCenter,
}) extends StatelessWidget {
  static Widget buildCell(BuildContext context, base.TableHeaderCellScope header) => WinDetailsHeader(scope: header);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final secondary = Color(skin.dark ? 0xffdbdbdb : 0xff4c607a);
    final title = scope.header.column.title;
    final body =
        child ??
        (title is String
            ? Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1.25, color: secondary),
              )
            : scope.content);
    // 自定义表头会替代基础表格的 headerCell，分隔线也必须在此处与热区共用外框。
    final frame = core.Style(
      options: skin.lines,
      width: '100%',
      height: '100%',
      padding: .zero,
      bgColor: background,
      border: .only(borderRight: .new(borderColor: .new(skin.dark ? 0xff454545 : 0xffe6e6e6))),
    );
    final content = Stack(
      children: [
        Positioned.fill(
          left: 8,
          right: 7,
          top: 2,
          child: Align(alignment: alignEnd ? .centerRight : .centerLeft, child: body),
        ),
        if (scope.sorted)
          Positioned.fill(
            left: 6,
            right: 6,
            child: Align(
              alignment: indicatorAlignment,
              child: WinIcon(scope.ascending == true ? .up : .down, size: 9, color: secondary),
            ),
          ),
      ],
    );
    return Semantics(
      header: true,
      value: scope.sorted
          ? scope.ascending == true
                ? '升序'
                : '降序'
          : null,
      child: scope.toggleSort == null
          ? Div(style: frame, child: content)
          : WinCommandButton(
              style: frame.copyWith(
                onHover: core.Style(bgColor: .new(skin.dark ? 0xff354755 : 0xffd9ebf9)),
                onTap: core.Style(bgColor: .new(skin.dark ? 0xff2e556f : 0xffbcdcf5)),
              ),
              onPressed: scope.toggleSort,
              child: content,
            ),
    );
  }
}
