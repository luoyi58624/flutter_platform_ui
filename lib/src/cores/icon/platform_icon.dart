part of 'index.dart';

/// 当前组件预设的通用图标，通过 `ElComponentProvider.of(context).icons` 读取。
///
/// 返回 `IconData` 或 `ElIcon`，可直接传给按钮或 `ElView.child`，无需再包装。
abstract class ElPlatformIcons {
  const ElPlatformIcons();

  /// 使用桌面端的 Fluent UI 16px 线框图标。
  const factory ElPlatformIcons.desktop() = _DesktopPlatformIcons;

  /// 使用移动端的 Ionicons 图标。
  const factory ElPlatformIcons.mobile() = _MobilePlatformIcons;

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
class _DesktopPlatformIcons extends ElPlatformIcons {
  const _DesktopPlatformIcons();

  @override
  ElIcon get back => const ElIcon.iconify('fluent:arrow-left-16-regular', matchTextDirection: true);

  @override
  ElIcon get forward => const ElIcon.iconify('fluent:chevron-right-16-regular', matchTextDirection: true);

  @override
  ElIcon get close => const ElIcon.iconify('fluent:dismiss-16-regular');

  @override
  ElIcon get menu => const ElIcon.iconify('fluent:navigation-16-regular');

  @override
  ElIcon get more => const ElIcon.iconify('fluent:more-horizontal-16-regular');

  @override
  ElIcon get search => const ElIcon.iconify('fluent:search-16-regular');

  @override
  ElIcon get add => const ElIcon.iconify('fluent:add-16-regular');

  @override
  ElIcon get check => const ElIcon.iconify('fluent:checkmark-16-regular');

  @override
  ElIcon get expand => const ElIcon.iconify('fluent:chevron-down-16-regular');

  @override
  ElIcon get collapse => const ElIcon.iconify('fluent:chevron-up-16-regular');
}

/// 移动端使用 Ionicons，前进和返回箭头随文字方向翻转。
class _MobilePlatformIcons extends ElPlatformIcons {
  const _MobilePlatformIcons();

  @override
  ElIcon get back => const ElIcon.iconify('ion:chevron-back-outline', matchTextDirection: true);

  @override
  ElIcon get forward => const ElIcon.iconify('ion:chevron-forward-outline', matchTextDirection: true);

  @override
  ElIcon get close => const ElIcon.iconify('ion:close-outline');

  @override
  ElIcon get menu => const ElIcon.iconify('ion:menu-outline');

  @override
  ElIcon get more => const ElIcon.iconify('ion:ellipsis-vertical');

  @override
  ElIcon get search => const ElIcon.iconify('ion:search-outline');

  @override
  ElIcon get add => const ElIcon.iconify('ion:add-outline');

  @override
  ElIcon get check => const ElIcon.iconify('ion:checkmark-outline');

  @override
  ElIcon get expand => const ElIcon.iconify('ion:chevron-down-outline');

  @override
  ElIcon get collapse => const ElIcon.iconify('ion:chevron-up-outline');
}
