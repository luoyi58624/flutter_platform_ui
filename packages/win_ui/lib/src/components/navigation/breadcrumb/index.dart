import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, MenuItem, Stack, Text, TextPainter;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../../basic/menu_button/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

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

  static const _inset = 4.0;
  static const _lineHeight = 1.35;

  /// 地址栏切换为 WinInput 时复用路径标签的行框和文字留白。
  /// 两种状态传入同样的高度、字号和 16 像素前缀，外框使用 WinComponents.nativeEdges。
  static Style editorStyle({required double height, required double fontSize}) => .new(
    height: height,
    fontSize: fontSize,
    lineHeight: _lineHeight,
    padding: const .symmetric(horizontal: _inset),
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final direction = Directionality.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final leadingWidth = ControlSkin.prefixPadding.horizontal + 16;
    // 按同一行框度量和排版，避免含盘符的混排段与纯中文段分别按回退字体居中。
    // 测量和实际绘制使用同一套字体与强制行框，路径中英文混排时不发生基线跳动。
    final strut = StrutStyle(
      fontSize: fontSize,
      height: _lineHeight,
      leadingDistribution: .even,
      forceStrutHeight: true,
    );
    final style = Style(
      color: skin.controlInk,
      fontSize: fontSize,
      lineHeight: _lineHeight,
      direction: direction,
      maxLines: 1,
      textOverflow: .ellipsis,
      textOptions: .new(leadingDistribution: .even, strutStyle: strut),
    );
    final font = Style.toTextStyle(style);
    final paint = Div.maybeOf(context)?.textStyle.merge(font) ?? font;
    final rowHeight = math.max(height, scaler.scale(fontSize) * _lineHeight + 4);
    final buttonStyle = Style(
      onHover: Style(bgColor: Color(skin.dark ? 0xff354755 : 0xffd9ebf9)),
      onTap: Style(bgColor: Color(skin.dark ? 0xff2e556f : 0xffbcdcf5)),
    );
    // 量宽向上取整多出的部分留在末尾，不能平分到文字两侧，否则切换编辑时会跳动。
    final labelStyle = buttonStyle.copyWith(alignment: AlignmentDirectional.centerStart.resolve(direction));
    const arrow = 16.0;
    Widget chevron() => WinIcon(direction == TextDirection.ltr ? .right : .left, size: 10, color: skin.ink);

    double measure(String label) {
      final text = TextPainter(
        text: TextSpan(text: label, style: paint),
        strutStyle: strut,
        maxLines: 1,
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      final width = text.width.ceilToDouble() + _inset * 2;
      text.dispose();
      return width;
    }

    Widget editArea(Widget child) => onEdit == null
        ? child
        : Div(
            semantics: .new(onTap: onEdit),
            event: .new(onTap: (_) => onEdit!()),
            child: child,
          );

    return SizedBox(
      height: rowHeight,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final space = bounds.maxWidth;
          final lead = leading != null && space >= 76 ? leadingWidth : 0.0;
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
                    style: labelStyle,
                    onPressed: item.onPressed,
                    child: Padding(
                      padding: const .symmetric(horizontal: _inset),
                      child: Text(item.label, style: style),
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
                    child: Padding(
                      padding: ControlSkin.prefixPadding,
                      child: Center(child: leading),
                    ),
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
