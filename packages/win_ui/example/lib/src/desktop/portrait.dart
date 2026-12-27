import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'wallpaper.dart';

/// 帐户设置、开始菜单和登录区使用相同头像。用户名称不改变虚拟用户目录的路径。
class const AccountPortrait({
  super.key,
  required final AccountPicture picture,
  required final double size,
  final bool shell = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final prefs = DesktopSession.of(context).prefs;
    return WinPersonPicture(
      name: prefs.user,
      size: size,
      initials: picture == .silhouette ? '' : null,
      background: picture == .letters
          ? prefs.accent
          : shell
          ? prefs.shellInk.withValues(alpha: .24)
          : null,
      foreground: picture == .silhouette && shell ? prefs.shellInk : null,
      image: switch (picture) {
        .dusk => const WallpaperPicture(.dusk, fit: BoxFit.cover),
        .ocean => const WallpaperPicture(.ocean, fit: BoxFit.cover),
        _ => null,
      },
    );
  }
}
