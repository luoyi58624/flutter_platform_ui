import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tag, TagBuilder, TagState;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useEffect, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/ripple.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 Chip。分组、关闭、表单和键盘行为继承基础 [Tag]。
/// 可直接放进 `AndroidTagGroup` 或 `AndroidTagGroup.closable`，不额外建立选择模型。
class AndroidTag extends Tag {
  const AndroidTag({
    super.key,
    super.value,
    super.label,
    super.closable,
    super.onClose,
    super.disabled,
    super.focusNode,
    super.onPressed,
    super.event,
    super.style,
    this.type = .info,
    this.variant = .base,
    this.themeData,
    this.closeSemanticLabel,
  });

  /// 不参与分组的独立布尔标签，未显式绑定时沿用基础表单字段。
  const AndroidTag.toggle({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.label,
    super.closable,
    super.onClose,
    super.disabled,
    super.focusNode,
    super.onPressed,
    super.event,
    super.style,
    this.type = .info,
    this.variant = .base,
    this.themeData,
    this.closeSemanticLabel,
  }) : super.toggle();

  /// 语义色；info 沿用所在表面的前景色。
  final ThemeType type;

  /// 默认浅底；flat 实心，outline 描边，text 无底色。
  final ComponentVariant variant;

  /// 局部主题，优先于 [Tokens.tag]。
  final TagThemeData? themeData;

  /// 删除按钮读屏名称，默认在本地化操作名后附带文字标签。
  final String? closeSemanticLabel;

  @override
  TagBuilder get builder => _buildMaterial;

  /// 基础状态只构建一次热区，品牌内容在该状态内按当前选择重建。
  static Widget _buildMaterial(BuildContext context, TagState state) =>
      _TagBody(state: state, tag: state.widget as AndroidTag);
}
