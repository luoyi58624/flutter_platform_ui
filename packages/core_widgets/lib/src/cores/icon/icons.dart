import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../extensions/target_platform.dart' show TargetPlatformExt;
import 'icon.dart' show Icon;

/// 桌面端和移动端共用的平台图标集。
///
/// 返回 `IconData` 或 `Icon`，可直接传给按钮或 `Div.child`，无需再包装。
/// 基础控件的内置标记使用内联 SVG，跟随所在控件的 iconSize 和 iconColor，不依赖网络。
abstract class PlatformIcons {
  const PlatformIcons();

  /// 目标平台的默认图标集。需要跟随子树预设时使用 `ComponentProvider.of(context).icons`。
  static PlatformIcons get current =>
      defaultTargetPlatform.isDesktop ? const PlatformIcons.desktop() : const PlatformIcons.mobile();

  /// 桌面端预设，导航等通用操作采用 Fluent UI 16px 线框图标。
  const factory PlatformIcons.desktop() = _DesktopPlatformIcons;

  /// 移动端预设，导航等通用操作采用 Ionicons 图标。
  const factory PlatformIcons.mobile() = _MobilePlatformIcons;

  /// 返回上一页。
  Object get back;

  /// 前往下一层，例如列表行尾的导航箭头。
  Object get forward;

  /// 关闭当前窗口、面板或弹层。
  Object get close;

  /// 打开导航菜单或抽屉。
  Object get menu;

  /// 显示更多操作。
  Object get more;

  /// 菜单行尾的子菜单标记。桌面端指向下一级，触屏端表示原位展开。
  Object get submenu => const Icon.svg(
    '<svg viewBox="0 0 12 12"><path d="M4.5 2 8 6 4.5 10" fill="none" stroke="currentColor" '
    'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    matchTextDirection: true,
  );

  /// 搜索内容。
  Object get search;

  /// 新增一项。
  Object get add;

  /// 移除一项或减少数量。减号也用于复选框的部分选中状态，区别于关闭用的 [close]。
  Object get remove => const Icon.svg('<svg viewBox="0 0 12 12"><path fill="currentColor" d="M2 5h8v2H2z"/></svg>');

  /// 正确、确认操作或标记已选项。
  Object get check => const Icon.svg(
    '<svg viewBox="0 0 12 12"><path d="m2 6 2.7 2.7L10 3.4" fill="none" stroke="currentColor" '
    'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  );

  /// 展开折叠内容或打开下拉菜单。
  Object get expand;

  /// 收起展开的内容。
  Object get collapse;

  /// 树节点收起时的折线箭头。图标随阅读方向镜像，展开动画由 Tree 控制。
  Object get treeExpand => const Icon.svg(
    '<svg viewBox="0 0 12 12"><path d="M4 2 8 6 4 10" fill="none" stroke="currentColor" '
    'stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    matchTextDirection: true,
  );

  /// 表格详情行收起时的实心箭头，展开时由 Table 旋转至朝下。
  Object get tableExpand => const Icon.svg(
    '<svg viewBox="0 0 10 10"><path fill="currentColor" d="M1.5 0 8.5 5 1.5 10z"/></svg>',
    matchTextDirection: true,
  );

  /// 当前列按升序排列。
  Object get sortAscending =>
      const Icon.svg('<svg viewBox="0 0 8 8"><path fill="currentColor" d="M4 1.5 8 6.5H0z"/></svg>');

  /// 当前列按降序排列。
  Object get sortDescending =>
      const Icon.svg('<svg viewBox="0 0 8 8"><path fill="currentColor" d="M0 1.5h8l-4 5z"/></svg>');
}

/// 桌面预设使用 Fluent UI 16px 线框图标。
class _DesktopPlatformIcons extends PlatformIcons {
  const _DesktopPlatformIcons();

  @override
  Icon get back => const Icon.iconify('fluent:arrow-left-16-regular', matchTextDirection: true);

  @override
  Icon get forward => const Icon.iconify('fluent:chevron-right-16-regular', matchTextDirection: true);

  @override
  Icon get close => const Icon.iconify('fluent:dismiss-16-regular');

  @override
  Icon get menu => const Icon.iconify('fluent:navigation-16-regular');

  @override
  Icon get more => const Icon.svg(
    '<svg viewBox="0 0 18 18" fill="currentColor"><circle cx="4" cy="9" r="1.2"/>'
    '<circle cx="9" cy="9" r="1.2"/><circle cx="14" cy="9" r="1.2"/></svg>',
  );

  @override
  Icon get search => const Icon.iconify('fluent:search-16-regular');

  @override
  Icon get add => const Icon.iconify('fluent:add-16-regular');

  @override
  Icon get expand => const Icon.iconify('fluent:chevron-down-16-regular');

  @override
  Icon get collapse => const Icon.iconify('fluent:chevron-up-16-regular');
}

/// 移动端使用 Ionicons，前进和返回箭头随文字方向翻转。
class _MobilePlatformIcons extends PlatformIcons {
  const _MobilePlatformIcons();

  @override
  Icon get back => const Icon.iconify('ion:chevron-back-outline', matchTextDirection: true);

  @override
  Icon get forward => const Icon.iconify('ion:chevron-forward-outline', matchTextDirection: true);

  @override
  Icon get close => const Icon.iconify('ion:close-outline');

  @override
  Icon get menu => const Icon.iconify('ion:menu-outline');

  @override
  Icon get more => const Icon.svg(
    '<svg viewBox="0 0 18 18" fill="currentColor"><circle cx="9" cy="5" r="1.15"/>'
    '<circle cx="9" cy="9" r="1.15"/><circle cx="9" cy="13" r="1.15"/></svg>',
  );

  @override
  Icon get submenu => const Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="M4 6 8 2 12 6 M4 10 8 14 12 10" fill="none" stroke="currentColor" '
    'stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  );

  @override
  Icon get search => const Icon.iconify('ion:search-outline');

  @override
  Icon get add => const Icon.iconify('ion:add-outline');

  @override
  Icon get expand => const Icon.iconify('ion:chevron-down-outline');

  @override
  Icon get collapse => const Icon.iconify('ion:chevron-up-outline');
}
