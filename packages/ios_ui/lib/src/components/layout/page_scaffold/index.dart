import 'package:core_widgets/base_widgets.dart' show Scaffold, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';

/// 带导航栏、底部操作区和键盘避让的 iOS 页面。各栏分别消费对应的安全区。
class CupertinoPageScaffold extends StatelessWidget {
  /// 将正文放在 [navigationBar] 与 [bottomBar] 之间。透明浮动栏可按需让内容延伸到底部。
  const CupertinoPageScaffold({
    super.key,
    required this.child,
    this.navigationBar,
    this.bottomBar,
    this.backgroundColor,
    this.resizeToAvoidBottomInset = true,
    this.safeArea = true,
    this.extendBodyBehindNavigationBar = false,
    this.extendBody = false,
  });

  /// 页面内容。
  final Widget child;

  /// 顶部导航与底部工具栏。
  final Widget? navigationBar, bottomBar;

  /// 覆盖主题页面背景。
  final Color? backgroundColor;

  /// 键盘弹出时为正文预留空间。
  final bool resizeToAvoidBottomInset;

  /// 正文是否避开没有被栏占用的系统安全区。
  final bool safeArea;

  /// 让内容延伸至导航栏或底部栏背后。
  final bool extendBodyBehindNavigationBar, extendBody;

  @override
  Widget build(BuildContext context) {
    CupertinoComponents.of(context);
    final background = backgroundColor ?? Div.of(context).bgColor;
    return Scaffold(
      style: .new(bgColor: background, vars: {Tokens.currentBgColor: background}),
      appBar: navigationBar,
      body: child,
      footer: bottomBar,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      safeArea: safeArea,
      extendBodyBehindAppBar: extendBodyBehindNavigationBar,
      extendBody: extendBody,
    );
  }
}
