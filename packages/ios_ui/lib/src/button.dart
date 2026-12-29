import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart' show StyleTapExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';

/// iOS 操作按钮。外观跟随 [CupertinoComponents]，交互、焦点和读屏由 [Button] 处理。
class CupertinoButton extends StatelessWidget {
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
  Widget build(BuildContext context) => Button(
    onTap: onTap,
    event: event,
    disabled: disabled,
    block: block,
    autofocus: autofocus,
    focusNode: focusNode,
    semanticLabel: semanticLabel,
    style: _surface(context).merge(style),
    child: child,
  );

  /// 滤镜由基础按钮按实际圆角裁剪。内缘高光和外阴影只参与绘制，不挤占热区。
  static const _glass = Style(
    backdropFilter: .new(blur: 14, saturate: 1.35),
    border: .all(borderWidth: .7, borderColor: .new(0x66ffffff)),
    boxShadow: [
      .new(color: .new(0x1f000000), blurRadius: 10, offset: .new(0, 3)),
      BoxShadow(inset: true, color: .new(0x66ffffff), blurRadius: 2, offset: .new(0, 1)),
    ],
  );

  /// 只补品牌外观，高度、字号和圆角由基础按钮统一读取 [Tokens.button]。
  Style _surface(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final dark = vars.isDark;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final accent = vars.primary;
    final normalInk = modern ? vars.textColor : accent;
    final ink = style?.color ?? (_filled ? vars.white : normalInk);
    final muted = Color(dark ? 0x61ebebf5 : 0x613c3c43);
    final surface = Style(
      minWidth: style?.width == null ? 44 : null,
      padding: child is IconData ? const .all(8) : const .symmetric(horizontal: 16, vertical: 8),
      fontWeight: _filled ? .w600 : .w400,
      lineHeight: 22 / 17,
      textAlign: .center,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: _filled ? accent : null,
      onFocusVisible: .new(outline: .new(outlineColor: accent, outlineWidth: 2, outlineOffset: 2)),
      onDisabled: .new(
        cursor: SystemMouseCursors.basic,
        color: muted,
        iconColor: muted,
        vars: {Tokens.currentColor: muted},
        bgColor: _filled || modern ? .new(dark ? 0x3d767680 : 0x1e767680) : null,
      ),
    );
    if (!modern) {
      return surface.withTapFade(opacity: .4, duration: reduceMotion ? .zero : const .new(milliseconds: 180));
    }

    // 高对比度和禁用状态不合成背景滤镜；减少动态效果时只改变明暗。
    final glass = !disabled && !MediaQuery.highContrastOf(context);
    final fill = _filled ? accent : vars.cardColor;
    final background = glass ? fill.withValues(alpha: fill.a * (_filled ? .9 : .72)) : fill;
    final pressed = Color.alphaBlend(.new(dark ? 0x26ffffff : 0x18000000), style?.bgColor ?? background);
    final base = glass ? surface.merge(_glass) : surface;
    final feedback = base.copyWith(
      bgColor: background,
      onTap: Style(bgColor: pressed),
    );
    return reduceMotion ? feedback : feedback.withTapScale(scale: 1.04, duration: const .new(milliseconds: 140));
  }
}
