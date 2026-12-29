import 'dart:ui' as ui;

import 'package:core_widgets/base_widgets.dart' show Button, ButtonThemeData;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart' show StyleTapExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';

part 'button_lens.dart';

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

class _CupertinoButtonState extends State<CupertinoButton> {
  Alignment _light = .center;
  _ButtonLens? _lens;
  bool _requestedLens = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareLens();
  }

  @override
  void didUpdateWidget(CupertinoButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.disabled != widget.disabled || oldWidget.style != widget.style) _prepareLens();
  }

  /// 只为支持背景着色器的胶囊加载程序。加载期间沿用普通背景滤镜。
  Future<void> _prepareLens() async {
    if (_requestedLens || !ui.ImageFilter.isShaderFilterSupported || widget.disabled) return;
    final preset = ComponentProvider.maybeOf(context);
    if (preset is! CupertinoComponents || preset.version != .ios26 || MediaQuery.highContrastOf(context)) return;
    if (widget.style?.backdropFilter != null || widget.style?.borderRadius != null) return;
    _requestedLens = true;
    final program = await _ButtonLens.program;
    if (!mounted || program == null) return;
    setState(() => _lens = _ButtonLens(program.fragmentShader()));
  }

  @override
  void dispose() {
    _lens?.shader.dispose();
    super.dispose();
  }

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

  /// 斜入射光在左上和右下形成两段反光，侧面自然收窄，不画整圈边框。
  static const _reflections = <BoxShadow>[
    .new(color: .new(0x220b1128), blurRadius: 12, offset: .new(0, 3)),
    .new(inset: true, color: .new(0x17082848), blurRadius: 4, offset: .new(0, -.8)),
    .new(inset: true, color: .new(0x40ffffff), blurRadius: 3, offset: .new(-.8, -1.4), spreadRadius: -.5),
    .new(inset: true, color: .new(0x9cffffff), offset: .new(.7, .95), spreadRadius: -.15),
    .new(inset: true, color: .new(0x72ffffff), offset: .new(-.6, -.8), spreadRadius: -.2),
  ];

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
      style: surface.merge(widget.style),
      child: widget.child,
    );
  }

  /// 只补品牌外观，高度、字号和圆角由基础按钮统一读取 [Tokens.button]。
  Style _surface({required bool modern, required bool glass, required bool reduceMotion, required bool track}) {
    final vars = Div.of(context);
    final dark = vars.isDark;
    final style = widget.style;
    final filled = widget._filled;
    final accent = vars.primary;
    final normalInk = modern ? vars.textColor : accent;
    final ink = style?.color ?? (filled ? vars.white : normalInk);
    final muted = Color(dark ? 0x61ebebf5 : 0x613c3c43);
    final surface = Style(
      minWidth: style?.width == null ? 44 : null,
      padding: widget.child is IconData ? const .all(8) : const .symmetric(horizontal: 16, vertical: 8),
      fontWeight: filled ? .w600 : (modern ? .w500 : .w400),
      lineHeight: 22 / 17,
      textAlign: .center,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: filled ? accent : null,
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
    final capsule = style?.borderRadius == null && vars.getVar<ButtonThemeData>(Tokens.button)?.rounded == 999;
    final filter = (capsule ? _lens : null) ?? const Filter(blur: 6, saturate: 1.3);
    final feedback = surface.copyWith(
      bgColor: background,
      backdropFilter: glass ? filter : null,
      boxShadow: glass ? _reflections : null,
      transition: track ? const <TransitionStyle>[.field(.gradient, .new(milliseconds: 150), Curves.easeOut)] : null,
      onTap: Style(
        bgColor: pressed,
        gradient: track
            ? RadialGradient(center: _light, radius: 1.2, colors: const [.new(0x54ffffff), .new(0x00ffffff)])
            : null,
      ),
    );
    return reduceMotion
        ? feedback
        : feedback.withTapScale(scale: 1.04, duration: const .new(milliseconds: 175), curve: Curves.easeOutBack);
  }
}
