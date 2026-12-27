import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show MenuItem;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widgets.dart';

import 'command.dart';
import 'menu_button.dart';
import 'skin.dart';
import 'symbol.dart';

/// 地址路径中的一个层级。标题用于直接跳转，右边的小箭头只展开 [children]。
class const WinBreadcrumbItem({
  required final String label,
  required final VoidCallback onPressed,
  final List<MenuItem> children = const [],
  final Widget? icon,
});

/// 从末级开始保留路径，放不下的前级收在双箭头菜单里。窄窗也能访问所有层级。
/// 可通过 [onEdit] 在点击地址空白处时切换至应用自己的输入框。
class const WinBreadcrumb({
  super.key,
  required final List<WinBreadcrumbItem> items,
  final Widget? leading,
  final VoidCallback? onEdit,
  final double height = 24,
  final double fontSize = 12,
  final double maxItemWidth = 190,
  final String overflowLabel = '上级位置',
}) extends StatelessWidget {
  this : assert(height > 0 && fontSize > 0 && maxItemWidth > 0);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final direction = Directionality.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final style = DefaultTextStyle.of(context).style.copyWith(color: skin.ink, fontSize: fontSize, height: 1.2);
    final rowHeight = math.max(height, scaler.scale(fontSize) * 1.2 + 4);
    final buttonStyle = Style(
      onHover: Style(bgColor: Color(skin.dark ? 0xff354755 : 0xffd9ebf9)),
      onTap: Style(bgColor: Color(skin.dark ? 0xff2e556f : 0xffbcdcf5)),
    );
    const arrow = 16.0;
    Widget chevron() => WinIcon(direction == TextDirection.ltr ? .right : .left, size: 10, color: skin.ink);

    double measure(String label) {
      final text = TextPainter(
        text: TextSpan(text: label, style: style),
        maxLines: 1,
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      final width = text.width.ceilToDouble() + 10;
      text.dispose();
      return width;
    }

    Widget editArea(Widget child) =>
        onEdit == null ? child : GestureDetector(behavior: HitTestBehavior.opaque, onTap: onEdit, child: child);

    return SizedBox(
      height: rowHeight,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final space = bounds.maxWidth;
          final lead = leading != null && space >= 76 ? 26.0 : 0.0;
          final reserve = onEdit == null || !space.isFinite ? 0.0 : math.min(22.0, space * .14);
          final available = math.max(0.0, space - lead - reserve);
          var remaining = available;
          var first = items.length;
          final shown = <Widget>[];
          for (var i = items.length - 1; i >= 0; --i) {
            final item = items[i];
            final hasChildren = item.children.isNotEmpty;
            final suffix = hasChildren || i != items.length - 1 ? arrow : 0.0;
            final textWidth = measure(item.label);
            final goal = math.min(maxItemWidth, textWidth);
            final allowed = remaining - (i == 0 ? 0.0 : 25.0) - suffix;
            if (allowed < 22 || goal > allowed && shown.isNotEmpty) break;
            final labelWidth = math.min(goal, allowed);
            remaining -= labelWidth + suffix;
            first = i;
            shown.add(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WinCommandButton(
                    width: labelWidth,
                    height: rowHeight,
                    tooltip: labelWidth < textWidth ? item.label : null,
                    style: buttonStyle,
                    onPressed: item.onPressed,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(item.label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  if (hasChildren)
                    WinMenuButton(
                      items: item.children,
                      width: arrow,
                      height: rowHeight,
                      style: buttonStyle,
                      semanticLabel: '展开${item.label}',
                      child: chevron(),
                    )
                  else if (suffix > 0)
                    SizedBox(
                      width: arrow,
                      child: Center(child: chevron()),
                    ),
                ],
              ),
            );
          }
          return Row(
            mainAxisSize: space.isFinite ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (lead > 0)
                editArea(
                  SizedBox(
                    width: lead,
                    height: rowHeight,
                    child: Center(child: leading),
                  ),
                ),
              if (first > 0 && remaining > 0)
                WinMenuButton(
                  semanticLabel: overflowLabel,
                  width: math.min(25, remaining),
                  height: rowHeight,
                  style: buttonStyle,
                  items: [
                    for (final item in items.take(first).toList().reversed)
                      MenuItem(title: item.label, leading: item.icon, onPressed: item.onPressed),
                  ],
                  child: RotatedBox(
                    quarterTurns: 2,
                    child: SizedBox(
                      width: 15,
                      height: 10,
                      child: Stack(
                        children: [
                          chevron(),
                          PositionedDirectional(start: 5, child: chevron()),
                        ],
                      ),
                    ),
                  ),
                ),
              ...shown.reversed,
              if (space.isFinite) Expanded(child: editArea(const SizedBox.expand())),
            ],
          );
        },
      ),
    );
  }
}
