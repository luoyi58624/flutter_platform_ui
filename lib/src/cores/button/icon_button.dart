part of 'index.dart';

/// 仅展示图标的操作按钮。自定义图标保留自己的样式和尺寸。
class const ElIconButton({
  super.key,

  /// 图标数据或自定义图标组件。显式设置的图标尺寸优先于预设。
  required final Object icon,

  /// 覆盖预设表面样式，显式宽度或高度优先于默认触控边长。
  final ElButtonStyle? style,
  final ElThemeType? type,
  final ElComponentVariant? variant,
  final bool disabled = false,
  final bool loading = false,
  final FocusNode? focusNode,
  final bool autofocus = false,

  /// 供读屏软件识别的操作名称。
  final String? semanticLabel,
  final VoidCallback? onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final preset = ElComponentProvider.of(context).iconButtonStyleBuilder?.call(context, this) ?? const ElStyle();
    final local = style?.style;
    final compact = ElView.maybeOf(context)?.getVar<bool>(ElTokens.removeHitPadding) ?? false;
    final iconSize = local?.iconSize ?? preset.iconSize ?? 18;
    final size = local?.width ?? local?.height ?? (compact ? iconSize : preset.width ?? preset.height ?? iconSize);
    final face = preset
        .copyWith(
          width: size,
          height: size,
          alignment: preset.alignment ?? Alignment.center,
          iconSize: iconSize,
          userSelect: preset.userSelect ?? ElUserSelect.none,
        )
        .merge(local);
    return _fitButton(
      _buttonSurface(
        style: face,
        disabled: disabled,
        loading: loading,
        focusNode: focusNode,
        autofocus: autofocus,
        semanticLabel: semanticLabel,
        onPressed: onPressed,
        child: loading ? _progress(context, face) : _content(icon),
      ),
    );
  }
}
