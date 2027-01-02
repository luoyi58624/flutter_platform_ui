import 'dart:async' show Timer;
import 'dart:collection';
import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show internal, setEquals;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import 'item.dart';
import 'width.dart';
import '../../app/index.dart' show Components, Tokens;

part 'controller.dart';
part 'style.dart';
part 'state.dart';

/// [Tokens.tree]：多棵树共享的缩进与行样式。
@immutable
class const TreeThemeData({
  /// 每一级的缩进。
  final double? indent,

  /// 行文字、图标和状态。
  final Style? rowStyle,
}) implements ElMergeModel<TreeThemeData> {
  this : assert(indent == null || indent >= 0 && indent < double.infinity);

  @override
  TreeThemeData merge(TreeThemeData? other) => other == null
      ? this
      : .new(indent: other.indent ?? indent, rowStyle: rowStyle?.merge(other.rowStyle) ?? other.rowStyle);
}

/// 纵向虚拟树，宽行允许横向溢出。按固定行高挂载视口附近的展开节点。
///
/// [controller] 持有数据与状态，[style] 决定尺寸和外观，[event] 接收用户交互。
/// 默认提供行悬停、选中和键盘焦点反馈，显式传入 [TreeStyle] 可整份替换。
/// 控制器由调用方持有，卸载树之后再释放。
class const Tree({
  super.key,

  /// 数据、展开与单选；可通过 [TreeController.scrollState] 访问实际视口。
  required final TreeController controller,

  /// 行高、缩进、树与行的外观。传入空的 [TreeStyle] 可只保留结构布局。
  final TreeStyle? style,

  /// 用户交互回调。
  final TreeEvent event = const .new(),

  /// 在节点行的样式上下文中构建内容；返回 null 时使用节点 label。
  final Widget? Function(BuildContext context, TreeItem node)? builder,

  /// 激活分支时切换展开；启用后不再等待或处理行双击，适合移动端。
  final bool? expandOnTap,

  /// 分支同时支持单击和双击时，首击确认即选中，第二次按下即展开或收起，不再等待抬起。
  /// 省略时跟随平台。Windows 默认立即响应，其他平台等待双击判定结束。
  final bool? immediateTap,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  TreeState createState() => Components.instance.createTreeState();
}
