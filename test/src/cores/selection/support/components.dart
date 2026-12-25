import '../../../../support/ui.dart';

/// 固定句柄几何，按需给各方向加定位键并记录锚点。
class TestHandleStyle extends SelectionHandleStyle {
  const TestHandleStyle({this.keyOf, this.anchors});

  final Key Function(TextSelectionHandleType)? keyOf;
  final Map<TextSelectionHandleType, Offset>? anchors;

  @override
  SelectionHandleSpec build(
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
    const anchor = Offset(10, 0);
    anchors?[type] = anchor;
    final child = Div(
      key: const ValueKey('selection-handle-visual'),
      style: Style(bgColor: color),
    );
    final key = keyOf?.call(type);
    return (
      child: key == null ? child : KeyedSubtree(key: key, child: child),
      size: const Size(20, 20),
      anchor: anchor,
    );
  }
}

class TestComponents extends FeedbackProbe {
  const TestComponents();

  @override
  MagnifierStyle get magnifierStyle => const MaterialMagnifierStyle.android();

  @override
  SelectionHandleStyle get selectionHandleStyle => const TestHandleStyle();

  @override
  get floatingToolbarBuilder =>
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
