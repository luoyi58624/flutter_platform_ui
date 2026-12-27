import 'dart:ui' show ImageFilter;

import 'package:core_widgets/cores.dart' show ScrollDriver;
import 'package:core_widgets/style.dart' as core show Style;
import 'package:flutter/widgets.dart';

import '../controls/command.dart';
import '../controls/skin.dart';
import '../controls/tabs.dart' show WinScrollStrip;

/// 桌面浮出面板。只对裁剪范围采样模糊；关闭透明效果时不创建离屏滤镜。
class const WinFlyoutSurface({
  super.key,
  required final Widget child,
  final bool translucent = true,

  /// 半透明模式下覆盖在模糊背景上的底色浓度，关闭透明效果后底色完全不透明。
  final double tintOpacity = .92,
  final bool dark = true,
  final Color? color,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final background = color ?? Color(dark ? 0xff242424 : 0xfff3f3f3);
    assert(tintOpacity >= 0 && tintOpacity <= 1);
    final ink = Color(dark ? 0xffffffff : 0xff141414);
    Widget body = ColoredBox(
      color: background.withValues(alpha: translucent ? tintOpacity : 1),
      child: IconTheme.merge(
        data: IconThemeData(color: ink),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: ink, fontSize: 14),
          child: child,
        ),
      ),
    );
    if (translucent) body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: body);
    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 20, offset: Offset(0, 5))],
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(border: Border.all(color: Color(dark ? 0x18ffffff : 0x24000000))),
        child: ClipRect(child: body),
      ),
    );
  }
}

/// 任务栏在桌面中的停靠边。纵向停靠时仍然正向绘制图标和文字。
enum WinTaskbarEdge {
  bottom,
  left,
  right,
  top;

  bool get vertical => this == .left || this == .right;
  Axis get axis => vertical ? .vertical : .horizontal;

  /// 一行的高度或一列的宽度，可用于预留工作区、放置通知和拖动预览。
  double thickness({bool compact = false}) => vertical ? (compact ? 54 : 62) : (compact ? 30 : 40);
}

/// 可沿四边停靠的任务栏。首尾固定，任务区溢出时支持翻页和滚轮。
///
/// [leading] 通常放开始、搜索、任务视图；[trailing] 放通知区域。调用方按可用空间折叠命令。
/// [lanes] 为行数（侧边停靠时是列数）。[background] 只在任务之间的空白区域接收输入，
/// 可以在这里处理空白处的右键菜单或拖动，不抢按钮的点击。
class const WinTaskbar({
  super.key,
  required final List<Widget> tasks,
  final Widget? leading,
  final Widget? trailing,
  final Widget? background,
  final WinTaskbarEdge edge = WinTaskbarEdge.bottom,
  final int lanes = 1,
  final bool compact = false,
  final bool dark = true,
  final Color? color,
  final ScrollDriver? controller,
}) extends StatelessWidget {
  Widget _items(Color ink, double extent) {
    final vertical = edge.vertical;
    return Stack(
      fit: StackFit.expand,
      children: [
        ?background,
        Align(
          alignment: vertical ? Alignment.topCenter : AlignmentDirectional.centerStart,
          child: WinScrollStrip(
            label: '任务栏',
            foreground: ink,
            axis: edge.axis,
            controller: controller,
            child: SizedBox(
              width: vertical ? extent * lanes : null,
              height: vertical ? null : extent * lanes,
              child: Wrap(
                direction: vertical ? Axis.horizontal : Axis.vertical,
                children: [
                  for (final item in tasks)
                    SizedBox(
                      key: item.key == null ? null : ValueKey<Key>(item.key!),
                      width: vertical ? extent : null,
                      height: vertical ? (compact ? 30 : 40) : extent,
                      child: item,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(lanes >= 1);
    final skin = ControlSkin.of(context);
    final ink = Color(dark ? 0xffffffff : 0xff101010);
    final extent = edge.thickness(compact: compact);
    final base = color ?? Color(dark ? 0xf51a1a1a : 0xf5f3f3f3);
    return SizedBox(
      width: edge.vertical ? extent * lanes : null,
      height: edge.vertical ? null : extent * lanes,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: base,
          gradient: skin.aero
              ? LinearGradient(
                  begin: edge.vertical ? Alignment.centerLeft : Alignment.topCenter,
                  end: edge.vertical ? Alignment.centerRight : Alignment.bottomCenter,
                  colors: [Color.lerp(base, const Color(0xffffffff), .26)!, base.withValues(alpha: .86), base],
                )
              : null,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: ink),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ink, fontSize: 12),
            child: _BarScope(
              edge: edge,
              compact: compact,
              child: Flex(
                direction: edge.axis,
                crossAxisAlignment: .stretch,
                children: [
                  ?leading,
                  Expanded(child: _items(ink, extent)),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarScope extends InheritedWidget {
  const _BarScope({required this.edge, required this.compact, required super.child});
  final WinTaskbarEdge edge;
  final bool compact;

  @override
  bool updateShouldNotify(_BarScope oldWidget) => oldWidget.edge != edge || oldWidget.compact != compact;
}

/// 任务按钮。运行指示线和前台高亮相互独立，按下及键盘仍走普通命令按钮。
class const WinTaskButton({
  super.key,
  required final Widget child,
  required final String label,
  required final VoidCallback onPressed,
  final bool active = false,
  final bool running = false,

  /// 同一应用有多个窗口时显示退叠边线。由应用决定点击是切换还是显示分组预览。
  final bool grouped = false,
  final bool tooltip = true,
  final double width = 48,
  final Color? indicator,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color ?? const Color(0xffffffff);
    final bar = context.dependOnInheritedWidgetOfExactType<_BarScope>();
    final edge = bar?.edge ?? WinTaskbarEdge.bottom;
    final inset = active ? 0.0 : 4.0;
    final light = ink.computeLuminance() > .4;
    final fill = light ? const Color(0xffffffff) : const Color(0xff000000);
    return LayoutBuilder(
      builder: (context, box) {
        final height = box.hasBoundedHeight ? box.maxHeight : (bar?.compact == true ? 30.0 : 40.0);
        final cellWidth = box.constrainWidth(width);
        return SizedBox(
          width: cellWidth,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              WinCommandButton(
                onPressed: onPressed,
                width: cellWidth,
                height: height,
                tooltip: tooltip ? label : null,
                semanticLabel: label,
                selected: active,
                style: core.Style(
                  color: ink,
                  bgColor: active ? fill.withValues(alpha: .19) : const Color(0x00000000),
                  onHover: core.Style(bgColor: fill.withValues(alpha: active ? .25 : .12)),
                  onTap: core.Style(bgColor: fill.withValues(alpha: .24)),
                ),
                child: child,
              ),
              if (running && grouped)
                Positioned(
                  right: edge.vertical ? 1 : 4,
                  bottom: edge.vertical ? 4 : 1,
                  left: edge.vertical ? 1 : null,
                  top: edge.vertical ? null : 1,
                  height: edge.vertical ? 1 : null,
                  width: edge.vertical ? null : 1,
                  child: IgnorePointer(child: ColoredBox(color: fill.withValues(alpha: .32))),
                ),
              if (running)
                Positioned(
                  bottom: edge.vertical
                      ? inset
                      : edge == .bottom
                      ? 0
                      : null,
                  top: edge.vertical
                      ? inset
                      : edge == .top
                      ? 0
                      : null,
                  left: !edge.vertical
                      ? inset
                      : edge == .left
                      ? 0
                      : null,
                  right: !edge.vertical
                      ? inset
                      : edge == .right
                      ? 0
                      : null,
                  width: edge.vertical ? 3 : null,
                  height: edge.vertical ? null : 3,
                  child: IgnorePointer(child: ColoredBox(color: indicator ?? Color(light ? 0xff76b9ed : 0xff0078d4))),
                ),
            ],
          ),
        );
      },
    );
  }
}
