part of '../index.dart';

/// 内置句柄视觉的稳定标识。
const _handleVisualKey = ValueKey<String>('selection-handle-visual');

/// 光标水滴沿用编辑器原有的尺寸。
const _waterdropSize = Size(22, 11 * (math.sqrt2 + 1));

/// 两端光标共用的水滴句柄，尖端与光标底部对齐。
class _WaterdropHandle extends StatelessWidget {
  /// 创建光标水滴。
  const _WaterdropHandle({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: _waterdropSize, painter: _WaterdropPainter(color));
}

class _WaterdropPainter extends CustomPainter {
  const _WaterdropPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    canvas
      ..save()
      ..translate(radius, radius * math.sqrt2)
      ..rotate(math.pi / 4)
      ..translate(-radius, -radius)
      ..drawCircle(Offset(radius, radius), radius, paint)
      ..drawRect(Rect.fromLTWH(0, 0, radius, radius), paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_WaterdropPainter oldDelegate) => color != oldDelegate.color;
}

/// 桌面选区只有一层动作。焦点在可用项间循环，关闭和编辑器快捷键由宿主处理。
class _DesktopSelectionMenu extends StatelessWidget {
  const _DesktopSelectionMenu(this.items);

  final List<ContextMenuButtonItem> items;

  @override
  Widget build(BuildContext context) {
    final first = items.indexWhere((item) => item.onPressed != null);
    final color = context.el.currentColor;
    final highlight = ElStyle(bgColor: color.withValues(alpha: .1));
    final row = ElStyle(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      userSelect: .none,
      hovered: highlight,
      focused: highlight,
      disabled: const ElStyle(opacity: .36),
    );
    return FocusScope(
      autofocus: true,
      child: ElView(
        semantics: ElSemantics(container: true, explicitChildNodes: true, role: SemanticsRole.menu),
        style: ElStyle(
          width: 180,
          bgColor: context.el.cardColor,
          border: ElBorder.all(borderColor: color.withValues(alpha: .32)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [for (final (i, item) in items.indexed) _action(context, item, row, i == first)],
          ),
        ),
      ),
    );
  }

  Widget _action(BuildContext context, ContextMenuButtonItem item, ElStyle style, bool autofocus) {
    final run = item.onPressed;
    return ElView(
      key: ObjectKey(item),
      autofocus: autofocus,
      disabled: run == null,
      style: style,
      semantics: ElSemantics(container: true, role: SemanticsRole.menuItem, enabled: run != null, onTap: run),
      event: run == null
          ? null
          : ElEvent(
              onTap: (_) => run(),
              onKeyDown: (e) {
                switch (e.logicalKey) {
                  case LogicalKeyboardKey.arrowDown:
                    primaryFocus?.nextFocus();
                  case LogicalKeyboardKey.arrowUp:
                    primaryFocus?.previousFocus();
                  case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter || LogicalKeyboardKey.space:
                    run();
                  default:
                    return;
                }
                e.preventDefault();
              },
            ),
      child: ElFloatingToolbar.labelOf(context, item),
    );
  }
}
