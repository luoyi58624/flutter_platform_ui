import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show MenuItem;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';

import '../../basic/command/index.dart';
import '../../basic/action_button/index.dart' show WinMenuButton;
import '../../basic/symbol/index.dart';

/// Windows 命令栏。窄窗按整项折叠，保留原始顺序、选中态和禁用态。
/// 默认每项为 32 的方形，随外层高度约束调整，可通过按钮自己的 style.width 指定数值宽度。
/// 无界宽度下按内容收缩；方向键只在当前栏内移动，Tab 仍遵循窗口焦点顺序。
class const WinCommandBar({
  super.key,

  /// 按钮直接挂到命令栏；收纳时用 tooltip 或 semanticLabel 作为菜单名称。
  required final List<WinCommandButton> commands,
  final List<MenuItem> secondary = const [],
  final String moreLabel = '更多命令',
}) extends StatelessWidget {
  /// 没有单独说明的文字命令直接以其正文作为菜单项，不重复绘制前缀。
  MenuItem _overflow(WinCommandButton button) {
    final label = button.tooltip ?? button.semanticLabel;
    return .new(
      title: label ?? button.child,
      leading: label == null || button.child is String ? null : button.child,
      selected: button.selected,
      disabled: button.onPressed == null,
      onPressed: button.onPressed,
    );
  }

  /// 按实际可聚焦节点漫游，不为每项额外分配 FocusNode，也不把焦点移到隐藏项。
  KeyEventResult _move(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isAltPressed || keys.isControlPressed || keys.isMetaPressed || keys.isShiftPressed) return .ignored;
    final key = event.logicalKey;
    if (key != .arrowLeft && key != .arrowRight && key != .home && key != .end) return .ignored;
    final items = node.traversalDescendants.toList(growable: false);
    final index = items.indexWhere((n) => n.hasPrimaryFocus);
    if (index < 0) return .ignored;
    final rtl = Directionality.of(node.context!) == .rtl;
    final next = switch (key) {
      .home => 0,
      .end => items.length - 1,
      _ => (index + ((key == .arrowRight) != rtl ? 1 : -1)) % items.length,
    };
    items[next].requestFocus();
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    if (commands.isEmpty && secondary.isEmpty) return const SizedBox.shrink();
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _move,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final extent = bounds.constrainHeight(32);
          if (extent == 0 || bounds.maxWidth == 0) return const SizedBox.shrink();
          double widthOf(WinCommandButton item) => switch (item.style?.width) {
            num width when width > 0 && width.isFinite => width.toDouble(),
            _ => extent,
          };
          // 记录仍能放下更多按钮的最后一项。主命令全部放得下且没有次级命令时才用满宽度。
          var used = 0.0;
          var count = 0;
          for (final (index, command) in commands.indexed) {
            used += widthOf(command);
            if (used > bounds.maxWidth) break;
            final last = index == commands.length - 1 && secondary.isEmpty;
            if (last || used + extent <= bounds.maxWidth) count = index + 1;
          }
          final more = secondary.isNotEmpty || count < commands.length;
          return Row(
            mainAxisSize: .min,
            children: [
              for (final command in commands.take(count))
                SizedBox(
                  key: command.key == null ? null : ValueKey(command.key),
                  width: widthOf(command),
                  height: extent,
                  child: command,
                ),
              if (more)
                WinMenuButton(
                  tooltip: moreLabel,
                  style: .new(width: math.min(bounds.maxWidth, extent), height: extent),
                  getItems: () => [
                    for (final command in commands.skip(count)) _overflow(command),
                    if (count < commands.length && secondary.isNotEmpty) const .divider(),
                    ...secondary,
                  ],
                  child: const WinIcon(.more),
                ),
            ],
          );
        },
      ),
    );
  }
}
