import 'package:core_widgets/base_widgets.dart' show BottomTabBarState, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';
import '../../skin/selection/index.dart';
import '../tabs/index.dart' show IosTabsThemeData;

part 'ios18.dart';
part 'ios26.dart';

/// 外壳为空时直接在底栏绘制；有外壳时由浮动容器负责背景和安全区。
typedef _TabBarSkin = ({double label, Style bar, Style item, Style? shell});

/// 固定栏与浮动玻璃栏都只在松手时提交选中项。
class IosBottomTabBarState extends BottomTabBarState with GlassSurface {
  late bool _floatingBar;
  Style? _surface;

  @override
  Widget buildItem(Div item) =>
      _floatingBar ? GlassSelection.item(item) : TouchAction(enabled: !item.disabled, child: item);

  bool _holding = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!ControlSkin.of(context).liquid) _holding = false;
  }

  @override
  bool get needsLens => widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final inherited = vars.getVar<Style>(Tokens.bottomTabBar);
    var local = widget.style;
    final config = local?.vars?[Tokens.bottomTabBar] ?? inherited;
    final follow = config is! IosTabsThemeData || config.followFinger;
    if (local?.vars?.containsKey(Tokens.bottomTabBar) == true) {
      local = local!.copyWith(vars: {...?local.vars}..remove(Tokens.bottomTabBar));
    }
    _surface = inherited?.merge(local) ?? local;
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final active = widget.itemStyle?.onSelected?.color ?? vars.primary;
    final surface = IosTheme.of(context).barBackgroundColor ?? Color(vars.isDark ? 0xff232325 : 0xfffafafa);
    final appearance = skin.liquid
        ? _ios26(vars, active, surface, contrast, skin.selectionTransition(context))
        : _ios18(vars, active, surface, contrast);
    final shell = appearance.shell;
    _floatingBar = shell != null;
    final bar = buildBar(
      style: appearance.bar,
      itemStyle: appearance.item,
      labelStyle: .new(
        fontSize: appearance.label,
        maxLines: 1,
        softWrap: false,
        textOverflow: .ellipsis,
        lineHeight: 1.2,
        fontWeight: .w500,
        onSelected: const .new(fontWeight: .w600),
      ),
    );
    if (shell == null) {
      return TouchActionScope(followAxis: follow ? .horizontal : null, child: bar);
    }
    return _floating(
      shell,
      GlassSelection(
        skin: skin,
        tabs: true,
        followFinger: follow,
        onHoldChanged: (value) => setState(() => _holding = value),
        child: bar,
      ),
    );
  }

  /// 在版本基准高度上按系统字号增加标签所需空间。
  double _extraHeight(double label) =>
      (MediaQuery.textScalerOf(context).scale(label) - label).clamp(0.0, double.infinity) * 1.3;

  Style _itemStyle(
    Color active,
    Color inactive, {
    required Style pressed,
    double? radius,
    List<TransitionStyle>? transition,
  }) => .new(
    color: inactive,
    iconSize: 24,
    cursor: SystemMouseCursors.click,
    borderRadius: radius == null ? null : .circular(radius),
    onSelected: .new(color: _holding ? inactive : active),
    onTap: pressed,
    transition: transition,
    onDisabled: const .new(opacity: .36, cursor: SystemMouseCursors.basic),
    onFocusVisible: .new(outline: .new(outlineColor: active, outlineWidth: 2, outlineOffset: -2)),
  );
}
