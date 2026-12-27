import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tag, TagBuilder, TagState;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useEffect, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../theme.dart';

/// 标签卡面和删除按钮的共享外观，不影响基础分组和值绑定。
@immutable
class M2TagThemeData {
  const M2TagThemeData({this.style, this.closeStyle});

  /// 卡面的尺寸、颜色、内边距和状态样式。
  final Style? style;

  /// 独立删除按钮的样式。
  final Style? closeStyle;

  /// 按字段合并，卡面与删除按钮分别保留未覆盖的属性。
  M2TagThemeData merge(M2TagThemeData? other) => other == null
      ? this
      : M2TagThemeData(
          style: style?.merge(other.style) ?? other.style,
          closeStyle: closeStyle?.merge(other.closeStyle) ?? other.closeStyle,
        );
}

/// Material 2 Chip。分组、关闭、表单和键盘行为继承基础 [Tag]。
/// 可直接放进 `M2TagGroup` 或 `M2TagGroup.closable`，不额外建立选择模型。
class M2Tag extends Tag {
  const M2Tag({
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
  const M2Tag.toggle({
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

  /// 局部主题，优先于祖先 M2TagThemeData 变量。
  final M2TagThemeData? themeData;

  /// 删除按钮读屏名称，默认在本地化操作名后附带文字标签。
  final String? closeSemanticLabel;

  @override
  TagBuilder get builder => _buildMaterial;

  /// 基础状态只构建一次热区，品牌内容在该状态内按当前选择重建。
  static Widget _buildMaterial(BuildContext context, TagState state) =>
      M2Theme.withDefaults(context, (context) => _TagBody(state: state, tag: state.widget as M2Tag));
}

/// 48 像素热区转发按压到 32 像素视觉盒；波纹随选中标记导致的宽度变化重新布局。
class _TagBody extends HookWidget {
  const _TagBody({required this.state, required this.tag});

  final TagState state;
  final M2Tag tag;

  @override
  Widget build(BuildContext context) {
    final ripple = useMemoized(() => state.interactive ? M2RippleController() : null, [state.interactive]);
    useEffect(() => ripple?.dispose, [ripple]);
    final vars = Div.of(context);
    final config = (vars.getVar<M2TagThemeData>(M2TagThemeData) ?? M2TagThemeData()).merge(tag.themeData);
    final local = (config.style?.merge(tag.style) ?? tag.style)?.resolveEnvironment(
      context,
      selected: state.selected,
      disabled: state.disabled,
    );
    final accent = tag.type == .info ? vars.currentColor : vars.getThemeColor(tag.type);
    final tint = state.selectable && !state.selected ? vars.currentColor : accent;
    final backdrop = vars.currentBgColor;
    final fill =
        local?.bgColor ??
        switch (tag.variant) {
          .base => Color.alphaBlend(tint.withValues(alpha: state.selected ? .18 : .12), backdrop),
          .flat => tint,
          .outline || .text => null,
        };
    final background = fill == null ? backdrop : Color.alphaBlend(fill, backdrop);
    final ink =
        local?.color ??
        (tag.variant == .flat
            ? (M2Contrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white)
            : M2Contrast.readableInk(tint, background));
    // 典型字号保持 32 高；系统放大字号时保留单行文字和上下各 6 的留白。
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final lineHeight = scaler.scale(local?.fontSize ?? 14) * (local?.lineHeight ?? 20 / 14);
    final height = lineHeight > 20 ? lineHeight + 12 : 32.0;
    final hitHeight = local?.height ?? (height > 48 ? height : 48.0);
    final closeStyle = state.closable
        ? config.closeStyle?.resolveEnvironment(context, disabled: state.closeDisabled)
        : null;
    final end = state.closable ? Style.resolveLength(closeStyle?.width, 48) ?? 48.0 : 0.0;
    final direction = local?.direction ?? Directionality.of(context);
    final surface = Style(
      height: height,
      minWidth: state.interactive && local?.width == null ? 48 + end : null,
      direction: direction,
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      borderRadius: .circular(height / 2),
      clipBehavior: .antiAlias,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      padding: EdgeInsetsDirectional.only(start: state.selected ? 6 : 12, end: state.closable ? 0 : 12),
      bgColor: fill,
      border: tag.variant == .outline
          ? Border.all(borderColor: M2Contrast.readableInk(tint, backdrop, minimum: 3))
          : null,
      color: ink,
      iconColor: ink,
      iconSize: 18,
      fontSize: 14,
      lineHeight: 20 / 14,
    ).merge(local);
    final label = tag.label ?? (tag.isToggle ? null : tag.value);
    Widget content = Div(child: label);
    if (state.selected) {
      // 标签可被约束到比勾选图标更窄；Padding 先让文字省略，不让固定宽度的行挤出关闭列。
      content = Stack(
        alignment: AlignmentDirectional.centerStart,
        textDirection: direction,
        children: [
          Padding(padding: EdgeInsetsDirectional.only(start: 24).resolve(direction), child: content),
          const Div(child: Icons.check),
        ],
      );
    }
    final visual = Div(
      style: surface,
      disabled: state.disabled,
      selected: state.selected,
      child: state.closable
          ? Padding(
              padding: EdgeInsetsDirectional.only(end: end).resolve(direction),
              child: content,
            )
          : content,
    );
    Widget body = ripple == null ? visual : visual.withRipple(controller: ripple, color: ink);
    if (state.closable) {
      // 独立热区在卡面外，不经过卡面圆角裁剪。标签内预留等宽空列，两者没有重叠的文字。
      body = Stack(
        alignment: AlignmentDirectional.centerEnd,
        textDirection: direction,
        children: [body, _close(context, label, surface.iconColor ?? ink, closeStyle, hitHeight)],
      );
    }
    final item = state.buildItem(
      context,
      style: Style(
        minHeight: state.interactive || state.closable ? hitHeight : null,
        widthFactor: 1,
        heightFactor: 1,
        alignment: .center,
        userSelect: .none,
        cursor: state.disabled
            ? SystemMouseCursors.forbidden
            : state.interactive
            ? SystemMouseCursors.click
            : null,
        onDisabled: Style(opacity: .38),
        onFocusVisible: state.interactive
            ? Style(
                outline: Outline(outlineWidth: 2, outlineColor: M2Contrast.readableInk(accent, backdrop, minimum: 3)),
              )
            : null,
      ),
      child: body,
    );
    if (ripple == null) return item;
    final event = item.event ?? Event();
    return Div(
      style: item.style,
      focusNode: item.focusNode,
      semantics: item.semantics,
      selected: item.selected,
      disabled: item.disabled,
      event: event.copyWith(
        onTapDown: (details) {
          event.onTapDown?.call(details);
          ripple.down(details);
        },
        onTapUp: (details) {
          event.onTapUp?.call(details);
          ripple.up(details);
        },
        onTapCancel: (details) {
          event.onTapCancel?.call(details);
          ripple.cancel(details);
        },
      ),
      child: item.child,
    );
  }

  /// 删除动作由基础标签统一处理，只有按钮自身显示中心波纹。
  Widget _close(BuildContext context, Object? label, Color ink, Style? style, Object height) {
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    final action = labels?.deleteButtonTooltip ?? '移除标签';
    final icon = style?.iconColor ?? ink;
    return state.buildCloseButton(
      semanticLabel: tag.closeSemanticLabel ?? (label is String ? '$action $label' : action),
      style: Style(
        width: 48,
        height: height,
        alignment: .center,
        cursor: SystemMouseCursors.click,
        iconSize: 18,
        iconColor: icon,
        borderRadius: .circular(24),
        onDisabled: Style(opacity: state.disabled ? 1 : .38, cursor: SystemMouseCursors.forbidden),
      ).merge(style),
      itemBuilder: (button) => state.closeDisabled ? button : button.withRipple(center: true, radius: 16, color: icon),
      child: state.closeDisabled
          ? Icons.cancel
          : Builder(
              builder: (context) {
                // 白色图标的焦点圈必须留在实心底色内，不能画到卡面外的白底上。
                final flags = Div.of(context);
                final focus = flags.hasFocusVisible;
                return Div(
                  style: Style(
                    width: 32,
                    height: 32,
                    alignment: .center,
                    borderRadius: .circular(16),
                    bgColor: focus || flags.hasHover ? icon.withValues(alpha: focus ? .12 : .06) : null,
                    border: focus ? Border.all(borderColor: icon) : null,
                  ),
                  child: Icons.cancel,
                );
              },
            ),
    );
  }
}
