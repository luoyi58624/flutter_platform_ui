import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 只关闭框内直接子视口的浮动条；滚动行中的编辑器仍按自己的样式工作。
class FrameScope extends InheritedWidget {
  const FrameScope({super.key, required this.outer, required super.child});
  final ScrollHostPosition? outer;

  static bool hosts(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FrameScope>();
    return scope != null && scope.outer == ScrollScope.maybeOf(context);
  }

  @override
  bool updateShouldNotify(FrameScope oldWidget) => outer != oldWidget.outer;
}

/// 局部启用 Windows 10 应用样式，例如“设置”中的 32 像素表单和 20 像素勾选框。
/// 亮度、强调色和事件仍由外层 [WinComponents] 提供。移出该区域即恢复紧凑桌面控件。
class WinFluent extends InheritedTheme {
  const WinFluent({super.key, required super.child, this.enabled = true});

  /// 在现代页面的嵌入式工具栏内可显式恢复经典布局。
  final bool enabled;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<WinFluent>()?.enabled ?? false;

  @override
  Widget wrap(BuildContext context, Widget child) => WinFluent(enabled: enabled, child: child);

  @override
  bool updateShouldNotify(WinFluent oldWidget) => oldWidget.enabled != enabled;
}

/// Windows appearance for a subtree. The default flat style is Windows 10.
@immutable
class WinComponents extends Components {
  const WinComponents({this.win7 = false, this.accent, this.accentTitleBar = false, this.caretStyle});

  /// 让原生 Text、菜单和基础控件使用一致的中文后备字体，避免同一列表中混入不同字面高度。
  static const fontFallback = ['Microsoft YaHei UI', 'Microsoft YaHei', 'Noto Sans SC'];

  /// Opt into Aero surfaces, classic menu gutters and rounded controls.
  final bool win7;

  /// 可选的个性化强调色，未设置时仍按亮度与版本选择预设。
  final Color? accent;

  /// 激活的窗口是否在标题栏使用强调色。非活动窗口保持中性以标识前后关系。
  final bool accentTitleBar;

  /// 当前作用域内的插入光标预设。单个文本框指定的颜色、宽度或闪烁配置优先。
  final CaretStyle? caretStyle;

  /// 经典列表使用独立的滚动框；普通滚动区域仍保留浮动条，不遮挡固定列。
  @override
  ScrollbarBuilder get scrollbarBuilder =>
      (context) => FrameScope.hosts(context)
      ? const NoScrollbar()
      : WinFluent.of(context)
      ? const DesktopScrollbar(radius: 0, crossAxisMargin: 2, thickness: 2, activeThickness: 8)
      : const DesktopScrollbar(radius: 0, crossAxisMargin: 1, thickness: 7, activeThickness: 10);

  /// Subscribe to the nearest preset. Standalone controls use Windows 10.
  static WinComponents of(BuildContext context) => switch (ComponentProvider.of(context)) {
    WinComponents preset => preset,
    _ => const WinComponents(),
  };

  @override
  Style get style => super.style.merge(
    Style(
      fontFamily: 'Segoe UI',
      fontFamilyFallback: fontFallback,
      fontSize: win7 ? 12 : 14,
      vars: {
        Tokens.bgColor: const Color(0xfff0f0f0),
        Tokens.cardColor: const Color(0xffffffff),
        Tokens.textColor: const Color(0xff161616),
        ThemeType.primary: accent ?? Color(win7 ? 0xff0066cc : 0xff0078d4),
      },
      onDark: Style(
        vars: {
          Tokens.bgColor: const Color(0xff202020),
          Tokens.cardColor: const Color(0xff2b2b2b),
          Tokens.textColor: const Color(0xfff5f5f5),
          ThemeType.primary: accent ?? const Color(0xff60cdff),
        },
      ),
    ),
  );
}
