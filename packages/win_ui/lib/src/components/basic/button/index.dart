import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';

part 'win7.dart';
part 'win10.dart';

/// Windows 对话框按钮。与基础 [Button] 共用命中、键盘和读屏行为。
class WinButton extends StatelessWidget {
  const WinButton({
    super.key,
    required this.child,
    this.onTap,
    this.event,
    this.primary = false,
    this.disabled = false,
    this.block = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.style,
  });

  /// 按钮标题、图标或自定义内容。
  final Object child;

  /// 鼠标、空格和回车共用的激活回调；若配置了 [event] 的同名回调则以后者为准。
  final EventHandler<TapEventDetails>? onTap;
  final Event? event;

  /// Win7 使用蓝色强调边，Win10 使用实心强调色。不隐式劫持窗口的回车键。
  final bool primary;
  final bool disabled;
  final bool block;
  final bool autofocus;
  final FocusNode? focusNode;
  final String? semanticLabel;

  /// 最后合并的布局和外观覆盖。
  final Style? style;

  // 仅保存默认声明。样式不持有 Widget、回调或外部覆盖，随对应的外观预设一同释放。
  static final _primaryStyles = Expando<Style>();
  static final _regularStyles = Expando<Style>();

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final styles = primary ? _primaryStyles : _regularStyles;
    final defaults = styles[skin] ??= _defaults(skin);
    final noMotion = defaults.transition != null && MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Button(
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      disabled: disabled,
      block: block,
      onTap: onTap,
      event: event,
      style: (noMotion ? defaults.copyWith(transition: null) : defaults).merge(style),
      child: child,
    );
  }

  /// 尺寸及变体只由外观与主次类型决定，显式覆盖在缓存之外合并。
  Style _defaults(ControlSkin skin) {
    final base = Style(
      minWidth: skin.fluent ? 64 : 92,
      minHeight: skin.controlHeight,
      padding: const .symmetric(horizontal: 12, vertical: 3),
      fontSize: skin.controlFontSize,
      lineHeight: 1.25,
      iconSize: 14,
      cursor: SystemMouseCursors.basic,
      userSelect: .none,
      onFocusVisible: skin.focus,
      onDisabled: .new(color: skin.muted, iconColor: skin.muted, cursor: SystemMouseCursors.basic, boxShadow: const []),
    );
    if (skin.contrast) return base.merge(_contrast(skin));
    if (skin.aero) return base.merge(_aero(skin));
    return base.merge(skin.fluent ? _modern(skin) : _flat(skin));
  }

  Style _contrast(ControlSkin s) {
    final highlight = Style(bgColor: s.accent, color: s.onAccent, iconColor: s.onAccent);
    return .new(
      bgColor: primary ? s.accent : s.paper,
      color: primary ? s.onAccent : s.ink,
      iconColor: primary ? s.onAccent : s.ink,
      border: .all(borderColor: s.ink, borderWidth: 2),
      onHover: highlight,
      onTap: .new(bgColor: s.ink, color: s.paper, iconColor: s.paper),
      onDisabled: .new(
        bgColor: s.paper,
        border: .all(borderColor: s.muted, borderWidth: 2),
      ),
    );
  }
}
