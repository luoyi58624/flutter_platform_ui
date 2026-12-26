import 'package:el_annotation/el_annotation.dart' show $ElGenUtil, ElModelGenerator;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' hide Border;
import 'package:flutter/rendering.dart' show CustomClipper;
import 'package:flutter/services.dart' show MouseCursor;

import '../../cores/div/style/resolved/inherited_vars.dart';
import 'dimension.dart';
import 'style.dart';

part 'inherited.dart';
part 'resolved_box.dart';
part 'resolved.g.dart';

/// 级联结果：继承字段共享父级引用，盒字段始终属于当前节点。
@immutable
class ResolvedStyle {
  const ResolvedStyle({
    required this.inheritedText,
    required this.inheritedBox,
    required this.box,
    this.inheritedVars = InheritedVars.empty,
  });

  /// 根节点的默认样式。
  static const initial = ResolvedStyle(
    inheritedText: InheritedText.initial,
    inheritedBox: InheritedBox.initial,
    box: ResolvedBox.initial,
  );

  /// 文本继承字段。
  final InheritedText inheritedText;

  /// 光标、方向与图标等继承字段。
  final InheritedBox inheritedBox;

  /// 当前节点的盒模型与装饰字段。
  final ResolvedBox box;

  /// 后代共享的有效变量表。
  final InheritedVars inheritedVars;

  /// 当前节点可供通用绘制与构建使用的颜色。
  Color? get currentColor => inheritedText.color;

  /// 判断供后代共享的字段组引用是否变化。
  bool inheritedValuesDiffer(ResolvedStyle other) =>
      !identical(inheritedText, other.inheritedText) ||
      !identical(inheritedBox, other.inheritedBox) ||
      !identical(inheritedVars, other.inheritedVars);

  /// 替换已发生变化的字段组。
  ResolvedStyle copyWith({
    InheritedText? inheritedText,
    InheritedBox? inheritedBox,
    ResolvedBox? box,
    InheritedVars? inheritedVars,
  }) => ResolvedStyle(
    inheritedText: inheritedText ?? this.inheritedText,
    inheritedBox: inheritedBox ?? this.inheritedBox,
    box: box ?? this.box,
    inheritedVars: inheritedVars ?? this.inheritedVars,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResolvedStyle &&
          inheritedText == other.inheritedText &&
          inheritedBox == other.inheritedBox &&
          box == other.box &&
          inheritedVars == other.inheritedVars;
  @override
  int get hashCode => Object.hash(inheritedText, inheritedBox, box, inheritedVars);
}
