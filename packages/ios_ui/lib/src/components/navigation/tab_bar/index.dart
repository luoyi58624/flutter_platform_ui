import 'package:core_widgets/base_widgets.dart' show BottomTabBar, BottomTabBarItem;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../skin/glass.dart';
import '../../skin/selection/index.dart';

/// 受控的底部标签栏。页面内容与历史记录由调用方维护，切换外观不改变选中项。
/// 可按住左右滑动预览，默认移出栏后仍跟随指尖，在松手时才切页。iOS 26 额外显示玻璃透镜。
class CupertinoTabBar extends StatefulWidget {
  /// 建议放在基础 Scaffold.footer 中，至少提供两个标签。
  const CupertinoTabBar({
    super.key,
    required this.items,
    required this.onTap,
    this.currentIndex = 0,
    this.followFinger = true,
    this.activeColor,
    this.inactiveColor,
    this.style,
  });

  /// 按阅读顺序排列。支持 selectedIcon 和单项禁用；图标可以是自定义组件。
  final List<BottomTabBarItem> items;

  /// 当前页下标，从 0 开始。
  final int currentIndex;

  /// 从标签按下后，移到栏外仍按横坐标预览；松手激活最后跟随的可用标签。
  /// 设为 false 则移出取消。落在禁用项上、系统取消或从栏外起手都不会激活。
  final bool followFinger;

  /// 点击或用键盘激活可用项时调用。重复点击当前页也会通知，方便业务回到页首。
  final ValueChanged<int> onTap;

  /// 选中项与普通项的前景色。
  final Color? activeColor, inactiveColor;

  /// 整栏外观。数值高度不包含系统底部安全区。
  final Style? style;

  @override
  State<CupertinoTabBar> createState() => _TabBarState();
}

class _TabBarState extends State<CupertinoTabBar> with GlassSurface {
  bool _holding = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (CupertinoComponents.of(context).version != .ios26) _holding = false;
  }

  @override
  bool get needsLens => widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

  @override
  Widget build(BuildContext context) {
    assert(widget.items.length >= 2, 'CupertinoTabBar 至少需要两个标签。');
    assert(widget.currentIndex >= 0 && widget.currentIndex < widget.items.length, 'currentIndex 超出标签范围。');
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final active = widget.activeColor ?? vars.primary;
    final inactive =
        widget.inactiveColor ?? (modern || contrast ? vars.textColor : Color(vars.isDark ? 0xffaeaeb2 : 0xff74747a));
    final surface = CupertinoTheme.of(context).barBackgroundColor ?? Color(vars.isDark ? 0xff232325 : 0xfffafafa);
    final ink = vars.textColor;
    final label = modern ? 11.0 : 10.0;
    final motion = modern && MediaQuery.maybeDisableAnimationsOf(context) != true;
    final extra = (MediaQuery.textScalerOf(context).scale(label) - label).clamp(0.0, double.infinity);
    final rail = Style(
      height: (modern ? 62 : 49) + extra * 1.3,
      padding: modern ? const .all(4) : null,
      bgColor: contrast ? surface : surface.withValues(alpha: modern ? .72 : .88),
      borderRadius: modern ? .circular(999) : null,
      border: modern ? null : .only(borderTop: .new(borderColor: ink.withValues(alpha: .22), borderWidth: .5)),
      backdropFilter: contrast ? null : (modern && needsLens ? glassFilter : GlassSurface.fallback),
      boxShadow: modern && !contrast ? GlassSurface.reflections : null,
    ).merge(widget.style);
    final bar = BottomTabBar(
      selectedIndex: widget.currentIndex,
      onChanged: widget.onTap,
      children: widget.items,
      spacing: 2,
      style: modern ? .new(height: '100%', padding: rail.padding) : rail,
      itemBuilder: modern ? GlassSelection.item : (row) => TouchAction(enabled: !row.disabled, child: row),
      itemStyle: .new(
        color: inactive,
        iconSize: 24,
        cursor: SystemMouseCursors.click,
        borderRadius: modern ? .circular(999) : null,
        onSelected: .new(color: _holding ? inactive : active),
        onTap: modern
            ? .new(color: active, iconColor: active, transform: motion ? .scale(1.055) : null)
            : .new(color: active, iconColor: active, opacity: .58),
        transition: motion ? const [.field(.transform, .new(milliseconds: 155), Curves.easeOutBack)] : null,
        onDisabled: const .new(opacity: .36, cursor: SystemMouseCursors.basic),
        onFocusVisible: .new(outline: .new(outlineColor: active, outlineWidth: 2, outlineOffset: -2)),
      ),
      labelStyle: .new(
        fontSize: label,
        maxLines: 1,
        softWrap: false,
        textOverflow: .ellipsis,
        lineHeight: 1.2,
        fontWeight: .w500,
        onSelected: const .new(fontWeight: .w600),
      ),
    );
    // 经典底色延伸至屏幕边缘；浮动胶囊只包住内容，底部手势区由外层消费一次。
    if (!modern) {
      return TouchActionScope(followAxis: widget.followFinger ? .horizontal : null, allowMouseDrag: true, child: bar);
    }
    return SafeArea(
      top: false,
      minimum: const .fromLTRB(12, 6, 12, 8),
      child: Div(
        style: rail.copyWith(padding: null),
        child: GlassSelection(
          modern: true,
          tabs: true,
          followFinger: widget.followFinger,
          onHoldChanged: (value) => setState(() => _holding = value),
          child: bar,
        ),
      ),
    );
  }
}
