import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show MenuItem;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';

import '../../basic/command/index.dart';
import '../../basic/action_button/index.dart' show WinMenuButton;
import '../../basic/symbol/index.dart';

/// Windows 命令栏。窄窗按整项折叠，保留原始顺序、选中态和禁用态。
/// 无界宽度下按内容收缩；方向键只在当前栏内移动，Tab 仍遵循窗口焦点顺序。
class const WinCommandBar({
  super.key,

  /// 按钮直接挂到命令栏；收纳时用 tooltip 或 semanticLabel 作为菜单名称。
  required final List<WinCommandButton> commands,
  final List<MenuItem> secondary = const [],
  final double extent = 32,
  final String moreLabel = '更多命令',
}) extends StatelessWidget {
  this : assert(extent > 0 && extent < double.infinity);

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
          final slots = bounds.hasBoundedWidth ? (bounds.maxWidth / extent).floor() : commands.length + 1;
          final more = secondary.isNotEmpty || slots < commands.length;
          final count = more ? (slots - 1).clamp(0, commands.length) : commands.length;
          return Row(
            mainAxisSize: .min,
            children: [
              for (final command in commands.take(count))
                SizedBox.square(
                  key: command.key == null ? null : ValueKey(command.key),
                  dimension: extent,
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
