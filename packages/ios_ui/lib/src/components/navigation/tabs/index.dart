import 'package:core_widgets/base_widgets.dart' show TabItemState, TabsState, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';
import '../../skin/selection/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// iOS 标题栏和底栏的越界滑选，分别使用 [Tokens.tabs] 和 [Tokens.bottomTabBar] 配置。
class const IosTabsThemeData({
  /// 手指移出标题栏后继续跟随横坐标，松手才提交。
  final bool followFinger = true,
}) extends Style {
  @override
  Style merge(Style? other) => other is IosTabsThemeData ? other : super.merge(other);

  @override
  bool operator ==(Object other) => other is IosTabsThemeData && followFinger == other.followFinger;

  @override
  int get hashCode => followFinger.hashCode;
}

/// 标题排得下才允许滑选，否则把横向手势交给滚动视口。
class IosTabsState<T> extends TabsState<T> {
  late ControlSkin _skin;
  late StripSkin _appearance;
  bool _fixed = false;
  late double _scale;

  @override
  Style buildDefaultStyle() {
    _skin = ControlSkin.of(context);
    _scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, double.infinity);
    _appearance = _skin.liquid ? _ios26 : _ios18;
    final transition = _skin.selectionTransition(context);
    final vars = Div.of(context);
    final color = vars.textColor;
    return super.buildDefaultStyle().merge(
      .new(
        minHeight: _appearance.minHeight,
        padding: const .symmetric(horizontal: 8, vertical: 6),
        borderRadius: .circular(_appearance.itemRadius),
        color: color,
        iconColor: color,
        iconSize: 17,
        fontSize: 14,
        maxLines: 1,
        textOverflow: .ellipsis,
        onTap: _appearance.pressed(animated: transition != null),
        onDisabled: const .new(opacity: .36),
        onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
        transition: transition,
      ),
    );
  }

  @override
  double get minTabWidth => super.minTabWidth * _scale;

  @override
  Style buildTabStyle(BuildContext context, TabItemState<T> tab) => .new(
    fontWeight: tab.selected ? .w600 : .w500,
    bgColor: !_fixed && tab.selected ? Color(Div.of(context).isDark ? 0xff636366 : 0xffffffff) : null,
    cursor: tab.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
  );

  @override
  Widget buildTab(BuildContext context, TabItemState<T> tab, Div row) => _fixed ? GlassSelection.item(row) : row;

  @override
  Widget buildStrip(BuildContext context, Widget strip) {
    if (widget.tabs.isEmpty) return const SizedBox.shrink();
    final config = themeData;
    final rail = Style(
      padding: .all(_appearance.inset),
      borderRadius: .circular(_appearance.radius),
      bgColor: .new(Div.of(context).isDark ? 0xff2c2c2e : 0xffefeff0),
    );
    return Div(
      style: rail,
      child: LayoutBuilder(
        builder: (_, box) {
          _fixed = equalWidth && box.hasBoundedWidth && box.maxWidth >= widget.tabs.length * minTabWidth;
          return _fixed
              ? GlassSelection(
                  skin: _skin,
                  followFinger: config is! IosTabsThemeData || config.followFinger,
                  child: strip,
                )
              : strip;
        },
      ),
    );
  }
}
