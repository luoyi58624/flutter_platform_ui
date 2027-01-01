import 'package:core_widgets/base_widgets.dart' show AppBarState, AppBarThemeData, Button, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show EventHandler;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../../presentation/page_route/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';

/// iOS 导航栏的本地化返回和关闭说明。
class const IosAppBarThemeData({
  super.style,
  super.centerTitle,

  /// 普通返回按钮的读屏名称。
  final String? backButtonLabel,

  /// 全屏对话框的关闭按钮名称。
  final String? closeButtonLabel,
}) extends AppBarThemeData {
  @override
  IosAppBarThemeData merge(AppBarThemeData? other) {
    if (other == null) return this;
    final local = other is IosAppBarThemeData ? other : null;
    return .new(
      style: style?.merge(other.style) ?? other.style,
      centerTitle: other.centerTitle ?? centerTitle,
      backButtonLabel: local?.backButtonLabel ?? backButtonLabel,
      closeButtonLabel: local?.closeButtonLabel ?? closeButtonLabel,
    );
  }
}

/// 标题回退到当前路由。iOS 26 在正文滚入下方后才铺开材质。
class IosAppBarState extends AppBarState {
  @override
  IosAppBarThemeData get themeData => const IosAppBarThemeData().merge(super.themeData);

  @override
  Widget buildToolbar(covariant IosAppBarThemeData theme, Style? style) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final ios = IosTheme.of(context);
    final surface = ios.barBackgroundColor ?? Color(vars.isDark ? 0xff1c1c1e : 0xfff9f9fb);
    final route = ModalRoute.of(context);
    final page = route?.settings;
    final title = page is IosPage
        ? page.title
        : route is IosPageRoute
        ? route.title
        : null;
    final under = Style(
      bgColor: contrast ? surface : surface.withValues(alpha: .86),
      backdropFilter: contrast ? null : GlassSurface.fallback,
    );
    final liquid = skin.liquid;
    final resting = !liquid || contrast || ios.barBackgroundColor != null;
    return buildBar(
      style: Style(
        height: skin.navigationHeight,
        padding: .symmetric(horizontal: liquid ? 8 : 4),
        color: vars.textColor,
        fontSize: 17,
        fontWeight: .w600,
        border: liquid
            ? null
            : .only(borderBottom: .new(borderColor: vars.textColor.withValues(alpha: .23), borderWidth: .5)),
      ).merge(ios.textTheme.navTitleTextStyle).merge(resting ? under : null).merge(style),
      scrolledUnderStyle: liquid && !contrast ? under.merge(style) : null,
      // NavigationToolbar 把起始槽拉到整栏高度，玻璃按钮只需要居中。
      leadingSlot: (child) => Center(widthFactor: 1, child: child),
      backButtonBuilder: (_, {required close, required onTap}) => IosNavigationBarBackButton(
        onTap: onTap,
        close: close,
        semanticLabel: close ? theme.closeButtonLabel : theme.backButtonLabel,
      ),
      fallbackTitle: title,
      centerTitle: theme.centerTitle ?? true,
      middleSpacing: 6,
    );
  }
}

/// 可独立使用的返回按钮，自动适配从右到左的布局。默认先询问当前路由是否允许退出。
///
/// [close] 为 true 时使用关闭图标，适合全屏模态页。
class const IosNavigationBarBackButton({
  super.key,

  /// 使用关闭图标而不是方向箭头。
  final bool close = false,

  /// 覆盖默认的 Navigator.maybePop。
  final EventHandler<TapEventDetails>? onTap,

  /// 自定义读屏名称和样式。
  final String? semanticLabel,
  final Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Button(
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
