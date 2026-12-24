import 'package:el_annotation/el_annotation.dart'
    show $absent, $ElGenUtil, ElFieldGenerator, ElMergeModel, ElModelGenerator;

import '../../official_widgets.dart';
import '../div/index.dart' show BoxShadow, Filter, Style;
import 'appearance/shared.dart' show MobileActionStyle;

part 'appearance/desktop.dart';
part 'appearance/mobile.dart';
part 'style.g.dart';

/// 在面板内解析菜单样式，供弹出菜单、右键菜单和选区命令菜单复用。
typedef MenuStyleBuilder = MenuStyle Function(BuildContext context);

/// 同一层菜单中，前缀、后缀和快捷键列的显示与占位策略。
enum MenuSlotPolicy {
  /// 始终保留该列。
  always,

  /// 仅当本层至少一项有内容时统一保留。
  auto,

  /// 只在有内容的行显示该列。
  none,

  /// 整列隐藏，即使有内容也不构建、不占位。
  hidden,
}

/// 菜单面板及所有子菜单共享的样式。未指定的列策略默认为 [MenuSlotPolicy.auto]。
@ElModelGenerator.copy()
@immutable
class MenuStyle with _$MenuStyle {
  const MenuStyle({
    this.style,
    this.itemStyle,
    this.dividerStyle,
    this.groupStyle,
    this.leadingStyle,
    this.trailingStyle,
    this.shortcutStyle,
    this.leadingGap,
    this.shortcutGap,
    this.trailingGap,
    this.minShortcutWidth,
    this.leadingPolicy,
    this.trailingPolicy,
    this.shortcutPolicy,
    this.submenuOffset,
    this.submenuIcon,
    this.selectedIcon,
  }) : assert(leadingGap == null || leadingGap >= 0),
       assert(shortcutGap == null || shortcutGap >= 0),
       assert(trailingGap == null || trailingGap >= 0),
       assert(minShortcutWidth == null || minShortcutWidth >= 0);

  /// 面板外观及可继承的文字样式。
  /// 声明 [Style.width] 时，菜单行填满扣除内边距后的宽度；仅设置宽度上下限时按内容自适应。
  @ElFieldGenerator(useMerge: true)
  final Style? style;

  /// 行样式。桌面端通过 onFocus、onSelected 高亮，触屏预设仅通过 onTap 反馈按压。
  @ElFieldGenerator(useMerge: true)
  final Style? itemStyle;

  /// 分割线样式。未指定背景色时使用当前作用域的 `Tokens.dividerColor`。
  @ElFieldGenerator(useMerge: true)
  final Style? dividerStyle;

  /// 只读分组标题的样式，不参与行焦点或按压反馈。
  @ElFieldGenerator(useMerge: true)
  final Style? groupStyle;

  /// 前缀槽样式。使用固定宽度，省略时取图标大小，默认 16。
  @ElFieldGenerator(useMerge: true)
  final Style? leadingStyle;

  /// 后缀槽样式，宽度规则与 [leadingStyle] 相同。
  @ElFieldGenerator(useMerge: true)
  final Style? trailingStyle;

  /// 快捷键文字样式。留空时直接继承行文字色。设置样式但未指定颜色和透明度时，
  /// 仅将深色文字的 alpha 调整为原值的 54%，浅色文字保持原色。
  @ElFieldGenerator(useMerge: true)
  final Style? shortcutStyle;

  /// 前缀和标题之间的间距。
  final double? leadingGap;

  /// 标题和快捷键之间的最小间距。
  final double? shortcutGap;

  /// 标题或快捷键与后缀槽之间的最小间距，默认 0。
  final double? trailingGap;

  /// 快捷键列最小宽度，包含 [shortcutGap]。
  final double? minShortcutWidth;

  /// 前缀列占位策略。默认 [MenuSlotPolicy.auto]：本层有任一项带前缀时，
  /// 其余项也预留前缀宽度和 [leadingGap]，使标题对齐。
  final MenuSlotPolicy? leadingPolicy;

  /// 后缀列占位策略。默认 [MenuSlotPolicy.auto]：本层有任一项带后缀或子菜单时，
  /// 其余项也为后缀或子菜单箭头预留宽度。
  final MenuSlotPolicy? trailingPolicy;

  /// 快捷键列占位策略。默认 [MenuSlotPolicy.auto]：本层有任一项带快捷键时，
  /// 其余项也预留相同的列宽；设为 [MenuSlotPolicy.none] 可让无快捷键的标题使用这部分空间。
  /// [MenuSlotPolicy.hidden] 只隐藏提示，不影响外接键盘触发命令。
  final MenuSlotPolicy? shortcutPolicy;

  /// 桌面级联子菜单相对父行的偏移，水平负值表示向内覆盖父菜单边缘。
  /// 触屏子菜单从父项原位展开，不使用该偏移。
  final Offset? submenuOffset;

  /// 有子菜单且未设置后缀时使用的图标。留空时读取当前组件预设的 `PlatformIcons.submenu`。
  final Object? submenuIcon;

  /// 业务选中项未显式指定前缀时显示的标记；留空不自动添加标记。
  final Object? selectedIcon;

  /// 桌面菜单预设。面板按内容定宽，支持悬停、键盘焦点和级联展开状态。
  static const defaultDesktopStyle = _DesktopStyle.preset;

  /// 触屏菜单预设。与浮动工具条共用外观，隐藏快捷键提示但保留外接键盘操作。
  static const defaultMobileStyle = _MobileStyle.preset;
}
