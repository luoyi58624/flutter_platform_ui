// 文档选择与编辑器共用的内部内容、交互和附属层协议。

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style, StyleVariants;
import '../../div/div.dart' show Div;
import 'participant.dart';

export 'auto_scroll.dart';
export 'boundary.dart';
export 'chrome_host.dart';
export 'participant.dart';

part 'types.dart';
part 'actions.dart';
part 'gestures.dart';
part 'island.dart';

/// 文档和编辑器共享祖先的 [Style.onSelection]，未声明时使用半透明底色并保留原文字色。
({Color background, Color? foreground}) resolveSelectionColors(BuildContext context) {
  final inherited = Div.maybeOf(context)?.selectionStyle;
  return (background: inherited?.backgroundColor ?? const Color(0x553B82F6), foreground: inherited?.color);
}

/// 按级联优先级合并已激活变体的 onSelection，范围变化只触发绘制。
OnSelectionPaint extractOnSelectionPaint(Style? style, {int stateBits = 0}) {
  final paint = StyleVariants.selectionOf(style, stateBits);
  return paint == null ? .empty : .new(bgColor: paint.bgColor, color: paint.color);
}

/// [extractOnSelectionPaint] 的宿主侧 memo：输入 identity / 值不变时零重算。
///
/// 样式对象或状态位变化才重新提取；拖选重绘复用缓存。
final class OnSelectionPaintMemo {
  Style? _style;
  int _stateBits = 0;
  OnSelectionPaint? _result;

  /// 此前读到的颜色，首次读取前为空。
  OnSelectionPaint? get cached => _result;

  /// 取（必要时重算并缓存）提取结果。
  OnSelectionPaint resolve(Style? style, {int stateBits = 0}) {
    final cached = _result;
    if (cached != null && identical(style, _style) && stateBits == _stateBits) {
      return cached;
    }
    final result = extractOnSelectionPaint(style, stateBits: stateBits);
    _style = style;
    _stateBits = stateBits;
    _result = result;
    return result;
  }
}
