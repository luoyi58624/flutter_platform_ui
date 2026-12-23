import 'package:base_ui/base_ui.dart';

class TestComponents extends ElComponents {
  const TestComponents();

  @override
  get magnifierBuilder =>
      (_) => (
        size: const Size(100, 48),
        build: ({required focalPointOffset, required opacity}) => RawMagnifier(
          size: const Size(100, 48),
          focalPointOffset: focalPointOffset,
          decoration: MagnifierDecoration(opacity: opacity),
        ),
      );

  @override
  ({Widget child, Size size, Offset anchor})? Function(
    BuildContext, {
    required ElHandleDirection direction,
    required Color color,
    required double stemLength,
  })
  get handleBuilder =>
      (context, {required direction, required stemLength, required color}) => (
        child: ElView(
          key: const ValueKey('selection-handle-visual'),
          style: ElStyle(bgColor: color),
        ),
        size: const Size(20, 20),
        anchor: const Offset(10, 0),
      );
  @override
  get floatingToolbarBuilder =>
      (context, items, {required isAbove}) => Row(
        key: const ValueKey('selection-toolbar-visual'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            ElView(
              style: const ElStyle(userSelect: .none),
              event: ElEvent(onTap: (_) => item.onPressed?.call()),
              semantics: ElSemantics(container: true, mergeDescendants: true, button: true, onTap: item.onPressed),
              child: ElView(
                style: ElStyle(width: 40, height: 32),
                child: ElView(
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
