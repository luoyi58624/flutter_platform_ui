import 'package:core_widgets/base_widgets.dart' show AppBar;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'button.dart';
import 'components.dart';
import 'glass.dart';

/// 单行 iOS 导航栏。放在基础 Scaffold.appBar 时，由 [AppBar] 处理状态栏和路由返回。
class CupertinoNavigationBar extends StatelessWidget {
  /// middle 使用标题语义。左右操作建议使用 CupertinoButton。
  const CupertinoNavigationBar({
    super.key,
    this.leading,
    this.middle,
    this.trailing,
    this.automaticallyImplyLeading = true,
    this.ignoreStatusBar = false,
    this.backButtonLabel = '返回',
    this.closeButtonLabel = '关闭',
    this.style,
  });

  /// 阅读起始侧的组件，显式指定时替代自动返回按钮。
  final Widget? leading;

  /// 居中的单行标题，可以是文字或组件。空间不足时文字省略。
  final Object? middle;

  /// 阅读结束侧的操作。
  final Widget? trailing;

  /// 仅在当前路由可退出时补返回按钮，全屏对话框改用关闭按钮。
  final bool automaticallyImplyLeading;

  /// 嵌入已有安全区时可关闭状态栏占位和图标明暗管理。
  final bool ignoreStatusBar;

  /// 自动返回按钮和关闭按钮的本地化读屏名称。
  final String backButtonLabel, closeButtonLabel;

  /// 栏的局部样式，数值高度不包含顶部安全区。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final surface = Color(vars.isDark ? 0xff1c1c1e : 0xfff9f9fb);
    final under = Style(
      bgColor: contrast ? surface : surface.withValues(alpha: .86),
      backdropFilter: contrast ? null : GlassSurface.fallback,
    );
    return AppBar(
      ignoreStatusBar: ignoreStatusBar,
      style: Style(
        height: modern ? 56 : 44,
        padding: .symmetric(horizontal: modern ? 8 : 4),
        color: vars.textColor,
        fontSize: 17,
        fontWeight: .w600,
        border: modern
            ? null
            : .only(borderBottom: .new(borderColor: vars.textColor.withValues(alpha: .23), borderWidth: .5)),
      ).merge(modern && !contrast ? null : under).merge(style),
      scrolledUnderStyle: modern && !contrast ? under.merge(style) : null,
      child: AppBar.buildToolbar(
        context,
        leading: leading,
        automaticallyImplyLeading: automaticallyImplyLeading,
        backButtonBuilder: (_, {required close, required onTap}) => CupertinoButton(
          onTap: onTap,
          semanticLabel: close ? closeButtonLabel : backButtonLabel,
          style: const .new(width: 44, height: 44, padding: .zero, iconSize: 23),
          child: close ? _close : _back,
        ),
        title: middle,
        centerTitle: true,
        middleSpacing: 6,
        actions: [?trailing],
      ),
    );
  }

  // 使用内联图标，应用不需要注册额外字体或联网下载返回箭头。
  static const _back = Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="M15.5 3 6.5 12l9 9" stroke="currentColor" '
    'stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>',
    matchTextDirection: true,
  );
  static const _close = Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="m5 5 14 14M5 19 19 5" stroke="currentColor" '
    'stroke-width="2.5" stroke-linecap="round" fill="none"/></svg>',
  );
}
