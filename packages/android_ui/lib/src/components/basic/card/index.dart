import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show CardState;

import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// [Tokens.card] 的 Material 扩展。普通 Style 仍可独立指定卡面颜色、阴影与边框。
class const AndroidCardThemeData({
  /// 浮起、填充、描边、无底色。
  final ComponentVariant? variant,

  /// 显示进度条并暂停正文的动画和交互。
  final bool? loading,
}) extends Style {
  @override
  bool operator ==(Object other) =>
      other is AndroidCardThemeData && variant == other.variant && loading == other.loading;
  @override
  int get hashCode => Object.hash(variant, loading);
}

/// Material 卡片保留整卡激活和进度反馈，不向公共组件添加变体或加载参数。
class AndroidCardState extends CardState {
  late ComponentVariant _variant;

  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final base = theme.getStyle(Tokens.card);
    final inherited = base is AndroidCardThemeData ? base : null;
    var style = widget.style;
    final config = style?.vars?[Tokens.card];
    final data = config is AndroidCardThemeData ? config : null;
    // 实例的加载状态和变体不能改变内部嵌套的卡片。
    if (data != null) style = style!.copyWith(vars: {...?style.vars}..remove(Tokens.card));
    _variant = data?.variant ?? inherited?.variant ?? .base;
    final loading = data?.loading ?? inherited?.loading ?? false;
    final disabled = widget.disabled;
    final tap = widget.event?.onTap;
    final interactive = tap != null;
    final blocked = loading || disabled == true;
    final local = (base?.merge(style) ?? style)?.resolveEnvironment(context);
    final active = interactive && !blocked;
    final face = context.useM3 ? _m3Face(theme, active, local) : _m2Face(theme, active, local);
    final bg = local?.bgColor ?? face.bgColor;
    final fill = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    var ink = local?.color ?? (bg == null ? theme.currentColor : theme.textColor);
    if (local?.color == null && bg != null && ink.isDark == fill.isDark) {
      ink = fill.isDark ? white : black;
    }
    final surface = Style(
      width: '100%',
      color: ink,
      iconColor: ink,
      clipBehavior: .antiAlias,
      vars: {Tokens.currentColor: ink, if (bg != null) Tokens.currentBgColor: fill},
      cursor: active ? SystemMouseCursors.click : null,
      userSelect: active ? .none : null,
      onFocusVisible: active ? .new(outline: .new(outlineColor: theme.primary, outlineWidth: 2)) : null,
    ).merge(face).merge(local);
    final card = buildCard(
      style: surface,
      event: blocked ? null : Button.wrapEvent(event: widget.event),
      child: Stack(
        fit: .passthrough,
        children: [
          TickerMode(
            enabled: !loading,
            child: Div(
              style: const .new(width: '100%'),
              child: widget.child,
            ),
          ),
          if (loading)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 3,
              child: Progress(color: theme.primary, trackColor: theme.primary.withValues(alpha: .12)),
            ),
        ],
      ),
    );
    return Div(
      semantics: .new(
        button: interactive ? true : null,
        enabled: interactive ? !blocked : null,
        blockUserActions: blocked,
        onTap: interactive && !blocked ? Button.wrapSemantics(onTap: tap).properties.onTap : null,
      ),
      child: ExcludeFocus(
        excluding: blocked,
        child: AbsorbPointer(
          absorbing: blocked,
          child: interactive && disabled != true ? card.withRipple(opacity: context.useM3 ? null : .12) : card,
        ),
      ),
    );
  }
}
