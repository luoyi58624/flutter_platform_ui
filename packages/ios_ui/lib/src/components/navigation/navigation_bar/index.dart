import 'package:core_widgets/base_widgets.dart' show AppBar;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show EventHandler;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../../presentation/page_route/index.dart';
import '../../basic/button/index.dart';
import '../../skin/glass.dart';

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
    final theme = CupertinoTheme.of(context);
    final surface = theme.barBackgroundColor ?? Color(vars.isDark ? 0xff1c1c1e : 0xfff9f9fb);
    final route = ModalRoute.of(context);
    final page = route?.settings;
    final title = page is CupertinoPage
        ? page.title
        : route is CupertinoPageRoute
        ? route.title
        : null;
    final under = Style(
      bgColor: contrast ? surface : surface.withValues(alpha: .86),
      backdropFilter: contrast ? null : GlassSurface.fallback,
    );
    // NavigationToolbar 把前置槽强制拉到整栏高度，让槽位居中而不拉长玻璃按钮。
    Widget leadingSlot(Widget child) => Center(widthFactor: 1, child: child);
    return AppBar(
      ignoreStatusBar: ignoreStatusBar,
      style:
          Style(
                height: modern ? 56 : 44,
                padding: .symmetric(horizontal: modern ? 8 : 4),
                color: vars.textColor,
                fontSize: 17,
                fontWeight: .w600,
                border: modern
                    ? null
                    : .only(borderBottom: .new(borderColor: vars.textColor.withValues(alpha: .23), borderWidth: .5)),
              )
              .merge(theme.textTheme.navTitleTextStyle)
              .merge(modern && !contrast && theme.barBackgroundColor == null ? null : under)
              .merge(style),
      scrolledUnderStyle: modern && !contrast ? under.merge(style) : null,
      child: AppBar.buildToolbar(
        context,
        leading: leading == null ? null : leadingSlot(leading!),
        automaticallyImplyLeading: automaticallyImplyLeading,
        backButtonBuilder: (_, {required close, required onTap}) => leadingSlot(
          CupertinoNavigationBarBackButton(
            onTap: onTap,
            close: close,
            semanticLabel: close ? closeButtonLabel : backButtonLabel,
          ),
        ),
        title: middle ?? title,
        centerTitle: true,
        middleSpacing: 6,
        actions: [?trailing],
      ),
    );
  }
}

/// 可独立使用的返回按钮，自动适配从右到左的布局。默认先询问当前路由是否允许退出。
class CupertinoNavigationBarBackButton extends StatelessWidget {
  /// [close] 为 true 时使用关闭图标，适合全屏模态页。
  const CupertinoNavigationBarBackButton({super.key, this.close = false, this.onTap, this.semanticLabel, this.style});

  /// 使用关闭图标而不是方向箭头。
  final bool close;

  /// 覆盖默认的 Navigator.maybePop。
  final EventHandler<TapEventDetails>? onTap;

  /// 自定义读屏名称和样式。
  final String? semanticLabel;
  final Style? style;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    onTap: onTap ?? (_) => Navigator.of(context).maybePop(),
    semanticLabel: semanticLabel ?? (close ? '关闭' : '返回'),
    style: const Style(width: 44, height: 44, padding: .zero, iconSize: 23).merge(style),
    child: close ? _close : _back,
  );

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
