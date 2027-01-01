import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TagState;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';

part 'm2.dart';
part 'm3.dart';
part 'theme.dart';

/// Material 标签在视觉盒外保留独立操作热区，波纹随勾选标记调整尺寸。
class AndroidTagState extends TagState {
  AndroidRippleController? _ripple;
  late AndroidTagThemeData _theme;
  ThemeType get _type => _theme.type ?? .info;
  ComponentVariant get _variant => _theme.variant ?? .base;

  @override
  void dispose() {
    _ripple?.dispose();
    super.dispose();
  }

  @override
  Widget buildTag() {
    final ripple = interactive ? _ripple ??= AndroidRippleController() : null;
    final vars = Div.of(context);
    var style = widget.style;
    final localTheme = style?.vars?[Tokens.tag] as TagThemeData?;
    if (localTheme != null) style = style!.copyWith(vars: {...?style.vars}..remove(Tokens.tag));
    _theme = const AndroidTagThemeData().merge(vars.getVar<TagThemeData>(Tokens.tag)).merge(localTheme);
    final local = (_theme.style?.merge(style) ?? style)?.resolveEnvironment(
      context,
      selected: selected,
      disabled: disabled,
    );
    final accent = _type == .info ? vars.currentColor : vars.getColor(_type);
    final backdrop = vars.currentBgColor;
    final m3 = context.useM3;
    final (fill, ink, edge) = m3 ? _m3Chip(vars, accent, local) : _m2Chip(vars, accent, local);
    // 典型字号保持 32 高；系统放大字号时保留单行文字和上下各 6 的留白。
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final lineHeight = scaler.scale(local?.fontSize ?? 14) * (local?.lineHeight ?? 20 / 14);
    final height = lineHeight > 20 ? lineHeight + 12 : 32.0;
    final hitHeight = local?.height ?? (height > 48 ? height : 48.0);
    final closeStyle = closable ? _theme.closeStyle?.resolveEnvironment(context, disabled: closeDisabled) : null;
    final end = closable ? Style.resolveLength(closeStyle?.width, 48) ?? 48.0 : 0.0;
    final direction = local?.direction ?? Directionality.of(context);
    final surface = Style(
      height: height,
      minWidth: interactive && local?.width == null ? 48 + end : null,
      direction: direction,
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      borderRadius: .circular(m3 ? 8 : height / 2),
      clipBehavior: .antiAlias,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      padding: EdgeInsetsDirectional.only(start: selected ? 6 : 12, end: closable ? 0 : 12),
      bgColor: fill,
      border: edge == null ? null : .all(borderColor: edge),
      fontWeight: m3 ? .w500 : null,
      letterSpacing: m3 ? .1 : null,
      color: ink,
      iconColor: ink,
      iconSize: 18,
      fontSize: 14,
      lineHeight: 20 / 14,
    ).merge(local);
    final label = widget.label ?? (widget.isToggle ? null : widget.value);
    Widget content = Div(child: label);
    if (selected) {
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
      disabled: disabled,
      selected: selected,
      child: closable
          ? Padding(
              padding: EdgeInsetsDirectional.only(end: end).resolve(direction),
              child: content,
            )
          : content,
    );
    Widget body = ripple == null ? visual : visual.withRipple(controller: ripple, hoverOpacity: closable ? 0 : null);
    if (closable) {
      // 独立热区在卡面外，不经过卡面圆角裁剪。标签内预留等宽空列，两者没有重叠的文字。
      body = Stack(
        alignment: AlignmentDirectional.centerEnd,
        textDirection: direction,
        children: [body, _close(label, surface.iconColor ?? ink, closeStyle, hitHeight)],
      );
    }
    final item = buildItem(
      style: .new(
        minHeight: interactive || closable ? hitHeight : null,
        widthFactor: 1,
        heightFactor: 1,
        alignment: .center,
        userSelect: .none,
        cursor: disabled
            ? SystemMouseCursors.forbidden
            : interactive
            ? SystemMouseCursors.click
            : null,
        onDisabled: .new(opacity: .38),
        onFocusVisible: interactive
            ? .new(
                outline: .new(outlineWidth: 2, outlineColor: AndroidContrast.readableInk(accent, backdrop, minimum: 3)),
              )
            : null,
      ),
      child: body,
    );
    return ripple == null ? item : Div(event: ripple.event, child: item);
  }

  /// 删除动作由基础标签统一处理，只有按钮自身显示中心波纹。
  Widget _close(Object? label, Color ink, Style? style, Object height) {
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    final action = labels?.deleteButtonTooltip ?? '移除标签';
    final icon = style?.iconColor ?? ink;
    final glyph = widget.closeIcon ?? (context.useM3 ? Icons.close : Icons.cancel);
    return buildCloseButton(
      semanticLabel: _theme.closeSemanticLabel ?? (label is String ? '$action $label' : action),
      style: Style(
        width: 48,
        height: height,
        alignment: .center,
        cursor: SystemMouseCursors.click,
        iconSize: 18,
        iconColor: icon,
        borderRadius: .circular(24),
        onDisabled: .new(opacity: disabled ? 1 : .38, cursor: SystemMouseCursors.forbidden),
      ).merge(style),
      itemBuilder: (button) => closeDisabled
          ? button
          : button.withRipple(
              center: true,
              radius: 16,
              hoverRadius: 16,
              hoverOpacity: context.useM3 ? null : .06,
              color: icon,
            ),
      child: closeDisabled
          ? glyph
          : Builder(
              builder: (context) {
                // 白色图标的焦点圈必须留在实心底色内，不能画到卡面外的白底上。
                final flags = Div.of(context);
                final focus = flags.hasFocusVisible;
                return Div(
                  style: .new(
                    width: 32,
                    height: 32,
                    alignment: .center,
                    borderRadius: .circular(16),
                    bgColor: focus ? icon.withValues(alpha: .12) : null,
                    border: focus ? Border.all(borderColor: icon) : null,
                  ),
                  child: glyph,
                );
              },
            ),
    );
  }
}
