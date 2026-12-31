import 'package:el_annotation/el_annotation.dart' show $absent, $ElGenUtil, ElModelGenerator;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' hide Border;
import 'package:flutter/rendering.dart' show CustomClipper;
import 'package:flutter/services.dart' show MouseCursor;

import '../../cores/div/style/engin/inherited_vars.dart';
import 'dimension.dart';
import 'style.dart';

part 'inherited.dart';
part 'resolved_box.dart';
part 'resolved.g.dart';

/// 本地输入只有一个可空槽。调用方通过 [ResolvedStyle] 上的同名 getter 读取。
typedef LocalStyleValues = ({
  StyleOptions? options,
  TextOptions? textOptions,
  UserSelect? userSelect,
  Color? selectionColor,
  Color? selectionBackgroundColor,
});

/// 当前节点的级联结果。可继承的 [textStyle] 与段落对齐独立于本地排版和装饰。
@ElModelGenerator.copy(merge: false, generateEquality: false)
@immutable
class ResolvedStyle with _$ResolvedStyle {
  const ResolvedStyle({
    this.textStyle = initialTextStyle,
    this.local,
    this.textAlign,
    this.softWrap,
    this.textOverflow,
    this.maxLines,
    this.textDecorationLine,
    this.textBackgroundColor,
    this.inheritedBox = InheritedBox.initial,
    this.box = ResolvedBox.initial,
    this._vars = const {},
  });

  /// 根节点的默认文字外观。
  static const initialTextStyle = TextStyle(
    color: Color(0xff000000),
    fontSize: 15,
    height: 1.2,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// 根节点的默认样式。
  static const initial = ResolvedStyle();

  /// 子节点未覆盖文字属性时，直接共享父级的 Flutter 样式。
  final TextStyle textStyle;

  /// 仅作用在当前节点的值。更新时由 copyWith 一起替换，传 null 清除。
  final LocalStyleValues? local;

  /// 构造当前节点的局部配置。普通盒子不分配配置对象。
  static LocalStyleValues? localValues({
    StyleOptions? options,
    TextOptions? textOptions,
    UserSelect? userSelect,
    Color? selectionColor,
    Color? selectionBackgroundColor,
  }) {
    if (options == null &&
        textOptions == null &&
        userSelect == null &&
        selectionColor == null &&
        selectionBackgroundColor == null) {
      return null;
    }
    return (
      options: options,
      textOptions: textOptions,
      userSelect: userSelect,
      selectionColor: selectionColor,
      selectionBackgroundColor: selectionBackgroundColor,
    );
  }

  /// 本节点绘制选项，不向子节点传递。
  StyleOptions? get options => local?.options;

  /// 本段文字的高级排版选项。
  TextOptions? get textOptions => local?.textOptions;

  /// 本节点对文字选择的声明，未指定时由选择宿主沿实际边界查找。
  UserSelect? get userSelect => local?.userSelect;

  /// 本节点激活的选区文字色，与正文色和组件选中态无关。
  Color? get selectionColor => local?.selectionColor;

  /// 本节点激活的选区背景色。两种颜色独立回退，不在解析时展开祖先。
  Color? get selectionBackgroundColor => local?.selectionBackgroundColor;

  /// 继承自父级的段落对齐方式，未声明时按文字方向从行首排起。
  final TextAlign? textAlign;

  /// 仅当前节点是否允许自动换行。
  final bool? softWrap;

  /// 当前段落的溢出处理方式。
  final TextOverflow? textOverflow;

  /// 当前段落的最大行数，null 表示不限行数。
  final int? maxLines;

  /// 仅当前节点的装饰线。线条颜色和样式仍由 [textStyle] 继承。
  final TextDecoration? textDecorationLine;

  /// 当前文字的背景色，不向子节点传递。
  final Color? textBackgroundColor;

  /// 光标、方向与图标等继承字段。
  final InheritedBox inheritedBox;

  /// 当前节点的盒模型与装饰字段。
  final ResolvedBox box;

  final Map<Object, Object> _vars;

  /// 当前主题合并父级、本层和命中变体后的只读变量表。按键读取不订阅变化。
  /// 手动构造或 copyWith 替换时，传入的完整表同时用于亮、暗主题。
  Map<Object, Object> get vars => themeVars.current;

  /// 引擎内部保留两个主题，不能只把当前表传给后代。
  @internal
  ThemeVars get themeVars => .of(_vars);

  /// 当前节点可供通用绘制与构建使用的颜色。
  Color? get currentColor => textStyle.color;

  /// 仅在本地覆盖文字装饰或基线时派生样式，绘制和构建阶段共用此规则。
  TextStyle effectiveTextStyle([TextOptions? options]) {
    options ??= textOptions;
    if (textDecorationLine == null &&
        textBackgroundColor == null &&
        options?.leadingDistribution == null &&
        options?.textBaseline == null) {
      return textStyle;
    }
    return textStyle.copyWith(
      decoration: textDecorationLine,
      backgroundColor: textBackgroundColor,
      leadingDistribution: options?.leadingDistribution,
      textBaseline: options?.textBaseline,
    );
  }

  /// 仅可继承字段变化时才通知后代。
  bool inheritedValuesDiffer(ResolvedStyle other) =>
      textStyle != other.textStyle ||
      textAlign != other.textAlign ||
      inheritedBox != other.inheritedBox ||
      themeVars != other.themeVars;

  // 变量快照按值的运行时类型判等并缓存宽表差异，不能用生成器的集合深比较。
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResolvedStyle &&
          runtimeType == other.runtimeType &&
          textStyle == other.textStyle &&
          local == other.local &&
          textAlign == other.textAlign &&
          softWrap == other.softWrap &&
          textOverflow == other.textOverflow &&
          maxLines == other.maxLines &&
          textDecorationLine == other.textDecorationLine &&
          textBackgroundColor == other.textBackgroundColor &&
          inheritedBox == other.inheritedBox &&
          box == other.box &&
          themeVars == other.themeVars;

  @override
  int get hashCode => Object.hash(
    runtimeType,
    textStyle,
    local,
    textAlign,
    softWrap,
    textOverflow,
    maxLines,
    textDecorationLine,
    textBackgroundColor,
    inheritedBox,
    box,
    themeVars,
  );
}
