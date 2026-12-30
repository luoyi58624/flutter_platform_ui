part of '../menu.dart';

/// 定宽时只测量快捷键列，自适应时再测量标题。图标与间距使用行内已知的固定宽度。
class _MenuLayout extends SingleChildRenderObjectWidget {
  const _MenuLayout({
    required this.fillWidth,
    required this.minShortcutWidth,
    required this.pixelRatio,
    required super.child,
  });

  final bool fillWidth;
  final double minShortcutWidth;
  final double pixelRatio;

  @override
  _RenderMenuLayout createRenderObject(BuildContext context) => .new(fillWidth, minShortcutWidth, pixelRatio);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuLayout renderObject) {
    renderObject
      ..fillWidth = fillWidth
      ..minShortcutWidth = minShortcutWidth
      ..pixelRatio = pixelRatio;
  }
}

class _RenderMenuLayout extends RenderProxyBox {
  _RenderMenuLayout(this._fillWidth, this._minShortcutWidth, this._pixelRatio);

  double _pixelRatio;
  set pixelRatio(double value) {
    if (_pixelRatio == value) return;
    _pixelRatio = value;
    markNeedsLayout();
  }

  bool _fillWidth;
  set fillWidth(bool value) {
    if (_fillWidth == value) return;
    _fillWidth = value;
    markNeedsLayout();
  }

  double _minShortcutWidth;
  set minShortcutWidth(double value) {
    if (_minShortcutWidth == value) return;
    _minShortcutWidth = value;
    markNeedsLayout();
  }

  final cells = <_RenderMenuCell>{};

  @override
  void performLayout() {
    // Div 将显式宽度扣除 padding 后作为宽松上限；无界时仍需按内容定宽。
    final fill = constraints.hasBoundedWidth && (_fillWidth || constraints.hasTightWidth);
    // 独立标题和分组不占快捷键列。分别取最大值，避免把两行的最长内容拼成一行。
    var title = 0.0;
    var pairedTitle = 0.0;
    var shortcut = 0.0;
    var hasShortcut = false;
    var fixed = 0.0;
    for (final cell in cells) {
      if (cell.column == .hiddenShortcut) continue;
      if (cell.column == .shortcut) {
        final width = cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
        hasShortcut = true;
        shortcut = max(shortcut, width);
      } else {
        if (cell.column == .pairedTitle) fixed = max(fixed, cell.fixed);
        if (!fill) {
          final width = (cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0) + cell.fixed;
          if (cell.column == .pairedTitle) {
            pairedTitle = max(pairedTitle, width);
          } else {
            title = max(title, width);
          }
        }
      }
    }
    // 只对有文字的列取整一次。像素对齐的面板按物理像素向上取整，避免高 DPI 下
    // 多预留一个逻辑像素；空列和显式最小宽度仍保留原值。
    if (hasShortcut) {
      shortcut = max(_minShortcutWidth, (shortcut * _pixelRatio).ceilToDouble() / _pixelRatio);
      // 窄窗口至少为标题留出 24，剩余宽度才分给快捷键。
      shortcut = min(shortcut, max(0, constraints.maxWidth - fixed - 24));
      final column = BoxConstraints.tightFor(width: shortcut);
      invokeLayoutCallback<BoxConstraints>((_) {
        for (final cell in cells) {
          if (cell.column == .shortcut) cell.additionalConstraints = column;
        }
      });
    }
    final width = fill ? constraints.maxWidth : max(title, pairedTitle + shortcut);
    child!.layout(constraints.tighten(width: width), parentUsesSize: true);
    size = child!.size;
  }
}

/// 返回首行隐藏快捷键时保留原子树，但不参与当前面板测宽。
enum _MenuColumn { title, pairedTitle, shortcut, hiddenShortcut }

class _MenuCell extends SingleChildRenderObjectWidget {
  const _MenuCell({super.key, this.column = .title, this.fixed = 0, required super.child});

  final _MenuColumn column;
  final double fixed;

  @override
  _RenderMenuCell createRenderObject(BuildContext context) => _RenderMenuCell(column, fixed);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuCell renderObject) {
    renderObject
      ..fixed = fixed
      ..column = column;
  }
}

class _RenderMenuCell extends RenderConstrainedBox {
  _RenderMenuCell(this._column, this._fixed) : super(additionalConstraints: const BoxConstraints());

  late _RenderMenuLayout _layout;

  _MenuColumn _column;
  _MenuColumn get column => _column;
  set column(_MenuColumn value) {
    if (_column == value) return;
    _column = value;
    if (attached) _layout.markNeedsLayout();
  }

  double _fixed;
  double get fixed => _fixed;
  set fixed(double value) {
    if (_fixed == value) return;
    _fixed = value;
    if (attached) _layout.markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var ancestor = parent;
    while (ancestor is! _RenderMenuLayout) {
      ancestor = ancestor!.parent;
    }
    _layout = ancestor;
    _layout.cells.add(this);
  }

  @override
  void detach() {
    _layout.cells.remove(this);
    super.detach();
  }
}
