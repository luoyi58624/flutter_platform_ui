import 'package:core_widgets/base_widgets.dart' show ButtonState, ThemeType, TokenExt, Tokens, white;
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
  bool get _plain => widget.variant == .text || widget.variant == .outline;

  Alignment _light = .center;

  @override
  bool get needsLens =>
      !isRaw && !_plain && !disabled && widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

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
      !_plain &&
      !disabled &&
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
    final glass = !_plain && !disabled && skin.canUseGlass(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final vars = Div.of(context);
    final surface = skin.liquid && !_plain
        ? _ios26(
            vars,
            capsule: base.borderRadius == BorderRadius.circular(999),
            glass: glass,
            reduceMotion: reduceMotion,
            track: _track,
          )
        : _ios18(vars, reduceMotion: reduceMotion);
    // 纯图标沿用上下留白，四边等距。
    final content = widget.child is IconData ? base.copyWith(padding: EdgeInsets.all(themeData.padding!.top)) : base;
    return content.merge(surface).merge(IosTheme.of(context).textTheme.actionTextStyle);
  }

  /// 两个版本共用的 iOS 配色与禁用样式。
  Style _surface(StyleContext vars, {required Color normalInk, required bool fillDisabled}) {
    final dark = vars.isDark;
    final style = widget.style;
    final filled = _filled;
    final accent = vars.getColor(widget.type ?? ThemeType.primary);
    final ink = style?.color ?? (filled ? white : normalInk);
    final muted = Color(dark ? 0x61ebebf5 : 0x613c3c43);
    return .new(
      lineHeight: 22 / 17,
      textAlign: .center,
      cursor: SystemMouseCursors.click,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: filled ? accent : null,
      border: widget.variant == .outline && themeData.borderWidth! > 0
          ? .all(borderWidth: themeData.borderWidth, borderColor: widget.type == null ? themeData.borderColor : accent)
          : null,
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
