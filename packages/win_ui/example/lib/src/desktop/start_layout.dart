import 'dart:math' as math;

import 'package:win_example/src/ui.dart';

import 'catalog.dart';
import 'preferences.dart';

/// 开始菜单和个性化缩略图共用的几何规则。小屏只压缩本次显示，不重写用户的大屏偏好。
class StartLayout {
  StartLayout(this.area, this.prefs);

  final Size area;
  final DesktopPreferences prefs;
  static const groupWidth = 326.0;
  static const groupGap = 22.0;
  static const stride = groupWidth + groupGap;
  static const rail = 48.0;
  static const listWidth = 246.0;
  static final _catalog = DeskApp.values.where((a) => a.shownInStart).toList()
    ..sort((a, b) => a.group != b.group ? a.group.compareTo(b.group) : a.title.compareTo(b.title));
  List<DeskApp> get apps => _catalog.where(prefs.installed).toList();
  int get tileColumns => prefs.moreStartTiles ? 8 : 6;
  Color get tileTint => Color.alphaBlend(
    prefs.shellInk.withValues(alpha: prefs.useDarkShell ? .115 : .095),
    prefs.shellTint ?? Color(prefs.useDarkShell ? 0xff242424 : 0xfff3f3f3),
  );

  // 切换应用列表只增减一栏的宽度，不应让固定项随之缩小或挤落第二组。
  double get _base =>
      prefs.pinnedStart.isEmpty ? rail + listWidth + 16 : rail + (prefs.showAppList ? listWidth : 0) + groupWidth + 28;
  int get maxColumns => prefs.pinnedStart.isEmpty ? 1 : (1 + ((area.width - _base) / stride).floor()).clamp(1, 3);
  int get columns => prefs.startColumns.clamp(1, maxColumns);
  double height(double value) => value.clamp(math.min(288.0, area.height), area.height);

  Size size({int? groups, double? requestedHeight}) => prefs.fullStart
      ? area
      : Size(
          math.min(_base + ((groups ?? columns).clamp(1, maxColumns) - 1) * stride, area.width),
          height(requestedHeight ?? prefs.startHeight),
        );

  bool get single => prefs.fullStart || area.width < 585 || !prefs.showAppList || prefs.pinnedStart.isEmpty;
  bool get list => prefs.pinnedStart.isEmpty || !prefs.fullStart && prefs.showAppList;
}
