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

/// 选区宿主在执行动作后关闭弹层，避免提前清除动作所需的会话。
class _DesktopSelectionMenu extends StatelessWidget {
  const _DesktopSelectionMenu(this.items);

  final List<ContextMenuButtonItem> items;

  @override
  Widget build(BuildContext context) {
    final labels =
        Localizations.of<WidgetsLocalizations>(context, WidgetsLocalizations) ?? const DefaultWidgetsLocalizations();
    final modifier = defaultTargetPlatform == TargetPlatform.macOS ? '⌘' : 'Ctrl+';
    ElMenuItem action(ContextMenuButtonItem item) {
      final (title, key) = switch (item.type) {
        .cut => (labels.cutButtonLabel, 'X'),
        .copy => (labels.copyButtonLabel, 'C'),
        .paste => (labels.pasteButtonLabel, 'V'),
        .selectAll => (labels.selectAllButtonLabel, 'A'),
        .lookUp => (labels.lookUpButtonLabel, null),
        .searchWeb => (labels.searchWebButtonLabel, null),
        .share => (labels.shareButtonLabel, null),
        _ => (item.kind.name, null),
      };
      return ElMenuItem(
        title: item.label ?? title,
        shortcut: key == null ? null : '$modifier$key',
        disabled: item.onPressed == null,
        onPressed: item.onPressed,
      );
    }

    return ElMenu(
      style: ElComponentProvider.of(context).menuStyleBuilder(context),
      items: [for (final item in items) action(item)],
    );
  }
}
