import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TableState, Tokens, TableThemeData, TableHeaderCellScope;
import 'package:core_widgets/cores.dart' show Div, Positioned, Stack, Text;
import 'package:core_widgets/style.dart' as core show BorderSide, Style, TableStyle;
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../../layout/scroll_frame/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'theme.dart';

/// 资源管理器的详细信息视图，整表保留原生滚动步进、选区和列宽拖动。
class WinTableState extends TableState {
  @override
  bool get immediateTap => widget.immediateTap ?? true;

  @override
  ({Object check, Object remove, Object expand, Object ascending, Object descending}) get icons => const (
    check: WinIcon(.check, size: 12),
    remove: WinIcon(.remove, size: 12),
    expand: WinIcon(.right, size: 10),
    ascending: WinIcon(.up, size: 10),
    descending: WinIcon(.down, size: 10),
  );

  @override
  ({String selectAll, String select, String details, String ascending, String descending}) get labels =>
      super.labels ?? const (selectAll: '选择所有项目', select: '选择', details: '详细信息', ascending: '升序', descending: '降序');

  @override
  Widget buildTable() => WinScrollFrame(
    top: widget.controller.showHeader ? style.headerHeight ?? style.rowHeight : 0,
    verticalStep: style.rowHeight,
    child: super.buildTable(),
  );

  @override
  core.TableStyle buildDefaultStyle() {
    final theme = const WinTableThemeData().merge(Div.of(context).getVar<TableThemeData>(Tokens.table));
    final active = theme.active ?? true;
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final minRow = (scaler.scale(13) * 1.35).ceilToDouble() + 4;
    final selected = core.Style(
      bgColor: Color(skin.dark ? (active ? 0xff214865 : 0xff444444) : (active ? 0xffcce8ff : 0xffe5e5e5)),
      onHover: .new(bgColor: .new(skin.dark ? 0xff2d567a : 0xffb9dcfa)),
    );
    final line = core.BorderSide(borderColor: Color(skin.dark ? 0xff454545 : 0xffe5e5e5));
    final headerInk = Color(skin.dark ? 0xffe8e8e8 : 0xff4c607a);
    final config = core.TableStyle(
      gridLines: false,
      columnResizable: true,
      resizeHitSize: 5,
      rowHeight: 22,
      headerHeight: 30,
      minColumnWidth: 36,
      controlHitSize: 20,
      cellPadding: const .symmetric(horizontal: 7),
      table: .new(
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
        border: .only(borderBottom: line),
      ).merge(theme.headerStyle),
      headerCell: .new(
        options: skin.lines,
        border: .only(borderRight: line),
        onHover: .new(bgColor: .new(skin.dark ? 0xff353b42 : 0xffd9ebf9)),
      ),
      row: core.Style(
        // 单独对齐当前行底色，不移动行内文字或表格按逻辑行高分配的命中槽。
        options: const .new(snapDecoration: true, isAntiAlias: false),
        onHover: .new(bgColor: .new(skin.dark ? 0xff34414b : 0xffe5f3ff)),
        onSelected: selected,
      ).merge(theme.rowStyle),
      currentRow: selected.merge(theme.currentRowStyle),
      highlightCurrentRow: true,
      cell: const .new(maxLines: 1, textOverflow: .ellipsis, softWrap: false),
      sort: .new(width: 12, height: 10, alignment: .center, color: headerInk),
      sortActive: .new(color: headerInk),
      empty: .new(alignment: .center, color: skin.muted, fontSize: 13),
      fixedDividerColor: line.borderColor,
      fixedDividerWidth: skin.lineExtent(context),
      fixedColumnShadow: const [],
    );
    final style = theme.styleBuilder?.call(config) ?? config;
    final header = style.headerHeight ?? style.rowHeight;
    return math.min(style.rowHeight, header) >= minRow
        ? style
        : style.copyWith(rowHeight: math.max(style.rowHeight, minRow), headerHeight: math.max(header, minRow));
  }
}

/// 经典 Windows 表头。可在 [child] 放置两行资源读数，而不重写排序、列宽和读屏状态。
class const WinDetailsHeader({
  super.key,
  required final TableHeaderCellScope scope,
  final Widget? child,
  final Color? background,
  final bool alignEnd = false,

  /// 自定义的两行表头可把排序标记放在左上角，避开右对齐的大号读数。
  final AlignmentGeometry indicatorAlignment = Alignment.topCenter,
}) extends StatelessWidget {
  static Widget buildCell(BuildContext context, TableHeaderCellScope header) => WinDetailsHeader(scope: header);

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
                style: .new(fontSize: 13, lineHeight: 1.25, color: secondary, maxLines: 1, textOverflow: .ellipsis),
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
          child: Div(
            style: .new(alignment: alignEnd ? .centerRight : .centerLeft),
            child: body,
          ),
        ),
        if (scope.sorted)
          Positioned.fill(
            left: 6,
            right: 6,
            child: Div(
              style: .new(alignment: indicatorAlignment),
              child: WinIcon(scope.ascending == true ? .up : .down, size: 9, color: secondary),
            ),
          ),
      ],
    );
    return Div(
      semantics: .new(
        header: true,
        value: scope.sorted
            ? scope.ascending == true
                  ? '升序'
                  : '降序'
            : null,
      ),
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
