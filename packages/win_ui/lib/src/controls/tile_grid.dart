import 'dart:math' as math;

import 'package:core_widgets/style.dart' as core show Outline, Style;
import 'package:flutter/widgets.dart';

import 'command.dart';
import 'skin.dart';

/// 磁贴占用的单位格。相邻格的缝隙包含在合并后的磁贴内。
enum WinTileSize {
  small(1, 1),
  medium(2, 2),
  wide(4, 2),
  large(4, 4);

  const WinTileSize(this.columns, this.rows);
  final int columns, rows;
}

/// 布局与交互相互独立。[child] 可以是 [WinTileButton]、静态内容或外包了拖放与菜单的磁贴。
class const WinTileItem({required final Widget child, final WinTileSize size = WinTileSize.medium});

/// 从上到下、从行首到行尾依次找第一个能容纳磁贴的矩形空位，允许小磁贴补齐空洞。
///
/// 只需要有界宽度；高度随磁贴自动确定。默认每行可放三块中磁贴，不另建滚动视口。
/// [columns] 允许 4 到 24 列。极窄时单条缝隙至多占宽度的 1 / [columns]。
/// 子项有稳定的 key 时，修改大小或重排不会重新挂载对应的内容。
class const WinTileGrid({
  super.key,
  required final List<WinTileItem> items,
  final int columns = 6,
  final double spacing = 4,
}) extends StatelessWidget {
  this : assert(columns >= 4 && columns <= 24), assert(spacing >= 0 && spacing < double.infinity);

  /// 每行一个掩码，单次检查整段。限制在 24 位，Web 和桌面使用相同的移位语义。
  (int, int) _reserve(List<int> rows, WinTileSize size) {
    final mask = (1 << size.columns) - 1;
    for (var row = 0; ; row++) {
      for (var col = 0; col <= columns - size.columns; col++) {
        final bits = mask << col;
        var y = row;
        while (y < row + size.rows && (y >= rows.length || rows[y] & bits == 0)) {
          y++;
        }
        if (y != row + size.rows) continue;
        while (rows.length < y) {
          rows.add(0);
        }
        for (var i = row; i < y; i++) {
          rows[i] |= bits;
        }
        return (col, row);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (columns < 4 || columns > 24) throw RangeError.range(columns, 4, 24, 'columns');
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        assert(box.hasBoundedWidth, 'WinTileGrid 需要有界宽度。');
        final width = box.maxWidth;
        final gap = math.min(spacing, width / columns);
        final unit = (width + gap) / columns;
        final used = <int>[];
        final children = <Widget>[];
        for (final item in items) {
          final (x, y) = _reserve(used, item.size);
          children.add(
            PositionedDirectional(
              key: item.child.key == null ? null : ValueKey<Key>(item.child.key!),
              start: x * unit,
              top: y * unit,
              width: math.max(0, item.size.columns * unit - gap),
              height: math.max(0, item.size.rows * unit - gap),
              child: item.child,
            ),
          );
        }
        return SizedBox(
          width: width,
          height: math.max(0, used.length * unit - gap),
          child: Stack(children: children),
        );
      },
    );
  }
}

/// 单个可操作的磁贴。正文可传静态图标或实时内容；[image] 铺满底图，右下角的 [badge]
/// 可用于来源图标或计数。小尺寸自动隐藏题注和角标，但保留工具提示与读屏名称。
class const WinTileButton({
  super.key,
  required final String label,
  required final Widget child,
  final VoidCallback? onPressed,
  final Widget? image,
  final Widget? badge,
  final Color? background,
  final Color? foreground,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final base = background ?? Color(skin.dark ? 0xff404040 : 0xffe4e4e4);
    final picture = !skin.contrast && image != null;
    final ink = picture ? const Color(0xffffffff) : foreground ?? skin.ink;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.constrainWidth(box.hasBoundedWidth ? box.maxWidth : 106);
        final h = box.constrainHeight(box.hasBoundedHeight ? box.maxHeight : 106);
        final compact = w < 74 || h < 74;
        final marker = core.Outline(outlineWidth: 2, outlineColor: ink, outlineOffset: -2);
        return WinCommandButton(
          width: w,
          height: h,
          semanticLabel: label,
          tooltip: compact ? label : null,
          focusNode: focusNode,
          onPressed: onPressed,
          style: core.Style(
            color: ink,
            iconColor: ink,
            bgColor: base,
            onHover: core.Style(
              bgColor: Color.lerp(base, ink, .07),
              outline: marker.copyWith(outlineColor: ink.withValues(alpha: .48)),
            ),
            onTap: core.Style(bgColor: Color.lerp(base, ink, .23), outline: marker),
            onFocusVisible: core.Style(outline: marker),
          ),
          child: SizedBox.expand(
            child: DefaultTextStyle.merge(
              style: TextStyle(color: ink, fontSize: 12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (picture) ...[
                    ExcludeSemantics(child: image!),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [.5, 1],
                          colors: [Color(0x00000000), Color(0x99000000)],
                        ),
                      ),
                    ),
                  ],
                  Padding(
                    padding: EdgeInsets.only(bottom: compact ? 0 : 8),
                    child: Center(child: child),
                  ),
                  if (!compact)
                    PositionedDirectional(
                      start: 7,
                      end: badge == null ? 6 : 29,
                      bottom: 5,
                      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  if (!compact && badge != null)
                    PositionedDirectional(end: 7, bottom: 7, child: SizedBox.square(dimension: 17, child: badge)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
