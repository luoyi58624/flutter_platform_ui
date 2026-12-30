import 'package:core_widgets/base_widgets.dart' show Button, ButtonThemeData;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart' show StyleTapExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';
import 'glass.dart';
import 'theme.dart';

/// iOS 操作按钮。外观跟随 [CupertinoComponents]，交互、焦点和读屏由 [Button] 处理。
class CupertinoButton extends StatefulWidget {
  /// iOS 18 使用文字按钮，iOS 26 使用中性玻璃按钮。
  const CupertinoButton({
    super.key,
    required this.child,
    this.onTap,
    this.event,
    this.disabled = false,
    this.block = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.style,
  }) : _filled = false;

  /// 强调操作。iOS 18 使用实色填充，iOS 26 使用着色玻璃。
  const CupertinoButton.filled({
    super.key,
    required this.child,
    this.onTap,
    this.event,
    this.disabled = false,
    this.block = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.style,
  }) : _filled = true;

  final bool _filled;

  /// 文字、[IconData] 或自定义内容。
  final Object child;

  /// 指针、键盘和读屏共享的激活回调；显式的 [Event.onTap] 优先。
  final EventHandler<TapEventDetails>? onTap;

  /// 其他事件及键盘激活配置。
  final Event? event;

  /// 禁用交互并显示禁用外观。
  final bool disabled;

  /// 占满可用宽度并使用主题中的块级按钮高度。
  final bool block;

  /// 挂载时自动申请焦点。
  final bool autofocus;

  /// 调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 纯图标等无文字按钮的读屏名称。
  final String? semanticLabel;

  /// 在版本外观之后合并，可覆盖尺寸、配色和状态反馈。
  final Style? style;

  @override
  State<CupertinoButton> createState() => _CupertinoButtonState();
}

class _CupertinoButtonState extends State<CupertinoButton> with GlassSurface {
  Alignment _light = .center;

  @override
  bool get needsLens => !widget.disabled && widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

  /// 记录局部光源，按下、取消和滚动竞争仍由 Button 的按压态控制。
  void _trackLight(PointerEventDetails details) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final point = details.localPosition;
    final light = Alignment(
      (2 * point.dx / size.width - 1).clamp(-1.0, 1.0),
      (2 * point.dy / size.height - 1).clamp(-1.0, 1.0),
    );
    if (light != _light) setState(() => _light = light);
  }

  Event get _trackingEvent => (widget.event ?? const Event()).copyWith(
    onPointerDown: (details) {
      _trackLight(details);
      widget.event?.onPointerDown?.call(details);
    },
    onPointerMove: (details) {
      _trackLight(details);
      widget.event?.onPointerMove?.call(details);
    },
  );

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final glass = modern && !widget.disabled && !MediaQuery.highContrastOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final track = glass && !reduceMotion && widget.style?.gradient == null;
    final surface = _surface(modern: modern, glass: glass, reduceMotion: reduceMotion, track: track);
    return Button(
      onTap: widget.onTap,
      event: track ? _trackingEvent : widget.event,
      disabled: widget.disabled,
      block: widget.block,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      semanticLabel: widget.semanticLabel,
      style: surface.merge(CupertinoTheme.of(context).textTheme.actionTextStyle).merge(widget.style),
      child: widget.child,
    );
  }

  /// 在品牌层解析尺寸和圆角，基础按钮直接使用这里交付的整份样式。
  Style _surface({required bool modern, required bool glass, required bool reduceMotion, required bool track}) {
    final vars = Div.of(context);
    final theme = vars.getVar<ButtonThemeData>(Tokens.button);
    final dark = vars.isDark;
    final style = widget.style;
    final filled = widget._filled;
    final accent = vars.primary;
    final normalInk = modern ? vars.textColor : accent;
    final ink = style?.color ?? (filled ? vars.white : normalInk);
    final muted = Color(dark ? 0x61ebebf5 : 0x613c3c43);
    final surface = Style(
      minWidth: style?.width == null ? 44 : null,
      minHeight: style?.height == null ? theme?.heightFor(block: widget.block) : null,
      borderRadius: theme?.rounded == null ? null : .circular(theme!.rounded!),
      border: theme?.border,
      fontSize: theme?.fontSize,
      iconSize: theme?.iconSize,
      padding: widget.child is IconData ? const .all(8) : const .symmetric(horizontal: 16, vertical: 8),
      fontWeight: filled ? .w600 : (modern ? .w500 : .w400),
      lineHeight: 22 / 17,
      textAlign: .center,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: filled ? accent : theme?.bgColor,
      onFocusVisible: .new(outline: .new(outlineColor: accent, outlineWidth: 2, outlineOffset: 2)),
      onDisabled: .new(
        cursor: SystemMouseCursors.basic,
        color: muted,
        iconColor: muted,
        vars: {Tokens.currentColor: muted},
        bgColor: filled || modern ? .new(dark ? 0x3d767680 : 0x1e767680) : null,
      ),
    );
    if (!modern) {
      return surface.withTapFade(opacity: .4, duration: reduceMotion ? .zero : const .new(milliseconds: 180));
    }

    // 普通玻璃透出底层颜色，强调玻璃保留接近实色的色调，保证白色内容清晰。
    final fill = filled ? accent : vars.cardColor;
    final tint = filled ? .94 : (dark ? .56 : .46);
    final background = glass ? fill.withValues(alpha: fill.a * tint) : fill;
    final pressed = Color.alphaBlend(.new(dark ? 0x26ffffff : 0x18000000), style?.bgColor ?? background);
    final capsule = style?.borderRadius == null && theme?.rounded == 999;
    final filter = capsule ? glassFilter : GlassSurface.fallback;
    final feedback = surface.copyWith(
      bgColor: background,
      backdropFilter: glass ? filter : null,
      boxShadow: glass ? GlassSurface.reflections : null,
      transition: track ? const <TransitionStyle>[.field(.gradient, .new(milliseconds: 150), Curves.easeOut)] : null,
      onTap: Style(
        bgColor: pressed,
        gradient: track ? GlassSurface.glow(_light, dark: dark) : null,
      ),
    );
    return reduceMotion
        ? feedback
        : feedback.withTapScale(scale: 1.04, duration: const .new(milliseconds: 175), curve: Curves.easeOutBack);
  }
}
