part of 'index.dart';

/// 当前组件预设的通用图标，通过 `ElComponentProvider.of(context).icons` 读取。
///
/// 返回 `IconData` 或 `Icon`，可直接传给按钮或 `Div.child`，无需再包装。
abstract class PlatformIcons {
  const PlatformIcons();

  /// 使用桌面端的 Fluent UI 16px 线框图标。
  const factory PlatformIcons.desktop() = _DesktopPlatformIcons;

  /// 使用移动端的 Ionicons 图标。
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

  /// 搜索内容。
  Object get search;

  /// 新增一项。
  Object get add;

  /// 确认操作或标记已选项。
  Object get check;

  /// 展开折叠内容或打开下拉菜单。
  Object get expand;

  /// 收起展开的内容。
  Object get collapse;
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
  Icon get more => const Icon.iconify('fluent:more-horizontal-16-regular');

  @override
  Icon get search => const Icon.iconify('fluent:search-16-regular');

  @override
  Icon get add => const Icon.iconify('fluent:add-16-regular');

  @override
  Icon get check => const Icon.iconify('fluent:checkmark-16-regular');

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
  Icon get more => const Icon.iconify('ion:ellipsis-vertical');

  @override
  Icon get search => const Icon.iconify('ion:search-outline');

  @override
  Icon get add => const Icon.iconify('ion:add-outline');

  @override
  Icon get check => const Icon.iconify('ion:checkmark-outline');

  @override
  Icon get expand => const Icon.iconify('ion:chevron-down-outline');

  @override
  Icon get collapse => const Icon.iconify('ion:chevron-up-outline');
}
