import 'package:core_widgets/base_widgets.dart' show ButtonState, ButtonThemeData, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart' show StyleTapExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 玻璃光源、透镜和当前按钮共用一次挂载周期。
class IosButtonState extends ButtonState with GlassSurface {
  bool get _filled => widget.variant == .flat;

  Alignment _light = .center;

  @override
  bool get needsLens =>
      !widget.disabled && !widget.loading && widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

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

  bool get _track =>
      !widget.disabled &&
      !widget.loading &&
      widget.style?.gradient == null &&
      ControlSkin.of(context).canUseGlass(context) &&
      MediaQuery.maybeDisableAnimationsOf(context) != true;

  @override
  Event? buildEvent() {
    final event = super.buildEvent();
    if (!_track) return event;
    return (event ?? const Event()).copyWith(
      onPointerDown: (details) {
        _trackLight(details);
        widget.event?.onPointerDown?.call(details);
      },
      onPointerMove: (details) {
        _trackLight(details);
        widget.event?.onPointerMove?.call(details);
      },
    );
  }

  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    final glass = !widget.disabled && !widget.loading && skin.canUseGlass(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final vars = Div.of(context);
    final theme = vars.getVar<ButtonThemeData>(Tokens.button);
    final surface = skin.liquid
        ? _ios26(vars, theme, glass: glass, reduceMotion: reduceMotion, track: _track)
        : _ios18(vars, theme, reduceMotion: reduceMotion);
    return base.merge(surface).merge(IosTheme.of(context).textTheme.actionTextStyle);
  }

  /// 两个版本共用的 iOS 触控尺寸、颜色和禁用样式。
  Style _surface(
    StyleContext vars,
    ButtonThemeData? theme, {
    required Color normalInk,
    required FontWeight normalWeight,
    required bool fillDisabled,
  }) {
    final dark = vars.isDark;
    final style = widget.style;
    final filled = _filled;
    final accent = vars.getThemeColor(widget.type ?? .primary);
    final ink = style?.color ?? (filled ? vars.white : normalInk);
    final muted = Color(dark ? 0x61ebebf5 : 0x613c3c43);
    return Style(
      minWidth: style?.width == null ? 44 : null,
      minHeight: style?.height == null ? theme?.heightFor(block: widget.block) : null,
      borderRadius: theme?.rounded == null ? null : .circular(theme!.rounded!),
      border: theme?.border,
      fontSize: theme?.fontSize,
      iconSize: theme?.iconSize,
      padding: widget.child is IconData ? const .all(8) : const .symmetric(horizontal: 16, vertical: 8),
      fontWeight: filled ? .w600 : normalWeight,
      lineHeight: 22 / 17,
      textAlign: .center,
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
        bgColor: fillDisabled ? .new(dark ? 0x3d767680 : 0x1e767680) : null,
      ),
    );
  }
}
