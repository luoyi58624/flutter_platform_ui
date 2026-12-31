import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show TextSelectionHandleType;

/// 文档和编辑器共用的测试预设。动态切换时保留用例传入的样式实例。
class const TestSelectionComponents([final SelectionStyle? _style]) extends Components {
  @override
  SelectionStyle get selectionStyle => _style ?? const TestSelectionStyle();
}

/// 固定句柄几何，按需给各方向加定位键。
class TestSelectionStyle extends SelectionStyle {
  const TestSelectionStyle({this.handleKey});

  static const handleAnchor = Offset(10, 0);
  final Key Function(TextSelectionHandleType)? handleKey;

  @override
  SelectionHandleBuilder get handleBuilder => _buildHandle;

  SelectionHandleSpec _buildHandle(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) {
    final type = switch (direction) {
      .left => TextSelectionHandleType.left,
      .right => TextSelectionHandleType.right,
      .center => TextSelectionHandleType.collapsed,
    };
    final child = Div(
      key: const ValueKey('selection-handle-visual'),
      style: Style(bgColor: color),
    );
    final key = handleKey?.call(type);
    return (
      child: key == null ? child : KeyedSubtree(key: key, child: child),
      size: const Size(20, 20),
      anchor: handleAnchor,
    );
  }

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder {
    final builder = toolbarContentBuilder;
    return builder == null
        ? null
        : (context, state) =>
              SelectionMenus.toolbarWith(state, items: SelectionMenus.items(context, state), builder: builder);
  }

  /// 保留真实命令和定位，只替换工具栏的可观察内容。
  FloatingToolbarBuilder? get toolbarContentBuilder =>
      (context, items, {required isAbove}) => Row(
        key: const ValueKey('selection-toolbar-visual'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            Div(
              style: const Style(userSelect: .none),
              event: Event(onTap: (_) => item.onPressed?.call()),
              semantics: Semantics(container: true, mergeDescendants: true, button: true, onTap: item.onPressed),
              child: Div(
                style: Style(width: 40, height: 32),
                child: Div(
                  child: switch (item.title) {
                    'Copy' => '复制',
                    'Cut' => '剪切',
                    'Paste' => '粘贴',
                    'Select all' => '全选',
                    _ => item.title,
                  },
                ),
              ),
            ),
        ],
      );
}
