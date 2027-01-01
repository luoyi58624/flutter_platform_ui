import 'dart:async' show unawaited;
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show ExtentIndex;
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:el_storage/el_storage.dart' show ElStorage, ElStorageGroup;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' hide BoxShadow, TextPainter;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../app/index.dart' show Components, Tokens;
import '../../basic/button/button.dart';
import '../../forms/checkbox/checkbox.dart';
import 'column.dart';

part 'cache.dart';
part 'cells.dart';
part 'controller.dart';
part 'gutter.dart';
part 'sort.dart';
part 'style.dart';
part 'view.dart';
part 'viewport.dart';

// 表格库的分工：
//
// - gutter.dart         序号列测宽与单行绘制
// - column.dart         列配置与各类上下文，公开名称由 index.dart 列出
// - table_controller    数据、列、运行状态与命令（TableController）
// - style.dart          内部默认样式与行内控件反馈，公开 TableStyle 仍从 core_widgets/style.dart 导入
// - event.dart 入口      用户交互事件（TableEvent、TableSelectionChange）
// - table_view          装配：把 controller 状态投影成表头行 / 数据行 / 合计行（Table）
// - table_cells         表头与数据单元格、内置控件的构建
// - viewport.dart       固定区排版与正文稀疏行列，滚动范围由 Scroll 统一计算
// - table_sort / table_cache  稳定排序与配置持久化
