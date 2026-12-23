import 'dart:async' show unawaited;
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:el_storage/el_storage.dart' show ElStorage, ElStorageGroup;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../official_widgets.dart';
import '../div/index.dart'
    show
        ElBorder,
        ElBorderSide,
        ElEvent,
        ElEventDetails,
        ElKeyEventDetails,
        ElSemantics,
        ElStyle,
        ElTransform,
        ElTransition,
        ElTransitionField,
        ElView;
import '../scroll/internal/two_axis_scroll.dart' show TwoAxisScroll, TwoAxisScrollbar;
import '../stack/index.dart' show ElPositioned, ElStackView;

import 'column.dart';
import 'event.dart';
// 保留与实际 ElStyle 绘制一致的文字测量，不另复制样式适配器。
import 'gutter.dart' show OrdinalGutterHost, RenderOrdinalGutter;
import 'style.dart';

export 'column.dart'
    show
        ElTableColumn,
        ElTableColumnType,
        ElTableRow,
        ElTableRowPredicate,
        ElTableCellFormatter,
        ElTableHeaderBuilder,
        ElTableHeaderCellBuilder,
        ElTableCellBuilder,
        ElTableCellStyleBuilder,
        ElTableEmptyBuilder,
        ElTableRowStyleBuilder,
        ElTableSummaryCellBuilder,
        ElTableColumnFixed,
        ElTableSelectionState,
        ElTableSort,
        ElTableTagOption,
        ElTableHeaderCell,
        ElTableHeaderCellScope,
        ElTableCell,
        ElTableRowContext,
        ElTableSummaryCell;
export 'style.dart' show ElTableStyle;
export 'event.dart' show ElTableEvent, ElTableSelectionChange;

part 'cache.dart';
part 'cells.dart';
part 'controller.dart';
part 'sort.dart';
part 'view.dart';
part 'viewport.dart';

// 表格库的分工：
//
// - column.dart   列配置与各类上下文（独立库，公共入口整文件导出）
// - table_controller    数据、列、运行状态与命令（ElTableController）
// - table_style         外观（ElTableStyle）
// - table_event         用户交互事件（ElTableEvent）
// - table_view          装配：把 controller 状态投影成表头行 / 数据行 / 合计行（ElTableView）
// - table_cells         表头与数据单元格、内置控件的构建
// - table_viewport      唯一的双轴视口：纵向只挂载视口内的行，行内横向只挂载视口内的列
// - table_sort / table_cache  稳定排序与配置持久化

/// 序号列自定义值生成器，适合分页偏移或业务序号。

typedef _TableIndexBuilder = Object? Function(ElTableCell cell);
