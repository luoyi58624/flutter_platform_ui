part of '../menu.dart';

/// 定宽时只测量快捷键列，自适应时再测量标题。图标与间距使用行内已知的固定宽度。
class _MenuLayout extends SingleChildRenderObjectWidget {
  const _MenuLayout({required this.fillWidth, required this.minShortcutWidth, required super.child});

  final bool fillWidth;
  final double minShortcutWidth;

  @override
  _RenderMenuLayout createRenderObject(BuildContext context) => _RenderMenuLayout(fillWidth, minShortcutWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuLayout renderObject) {
    renderObject
      ..fillWidth = fillWidth
      ..minShortcutWidth = minShortcutWidth;
  }
}

class _RenderMenuLayout extends RenderProxyBox {
  _RenderMenuLayout(this._fillWidth, this._minShortcutWidth);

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
    var title = 0.0;
    var shortcut = 0.0;
    var fixed = 0.0;
    for (final cell in cells) {
      if (!cell.enabled) continue;
      if (cell.shortcut) {
        final width = cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
        shortcut = max(shortcut, max(_minShortcutWidth, width.ceilToDouble()));
      } else {
        fixed = max(fixed, cell.fixed);
        if (!fill) {
          final width = cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
          title = max(title, width + cell.fixed);
        }
      }
    }
    // 窄窗口至少为标题留出 24，剩余宽度才分给快捷键。
    shortcut = min(shortcut, max(0, constraints.maxWidth - fixed - 24));
    final column = BoxConstraints.tightFor(width: shortcut);
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final cell in cells) {
        if (cell.shortcut) cell.additionalConstraints = column;
      }
    });
    final width = fill ? constraints.maxWidth : title + shortcut;
    child!.layout(constraints.tighten(width: width), parentUsesSize: true);
    size = child!.size;
  }
}

class _MenuCell extends SingleChildRenderObjectWidget {
  const _MenuCell({super.key, this.shortcut = false, this.fixed = 0, this.enabled = true, required super.child});

  final bool shortcut;
  final double fixed;

  /// 返回首行隐藏的快捷键保留 State，但不再参与本层菜单的列宽测量。
  final bool enabled;

  @override
  _RenderMenuCell createRenderObject(BuildContext context) => _RenderMenuCell(shortcut, fixed, enabled);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuCell renderObject) {
    renderObject
      ..fixed = fixed
      ..enabled = enabled;
  }
}

class _RenderMenuCell extends RenderConstrainedBox {
  _RenderMenuCell(this.shortcut, this._fixed, this._enabled) : super(additionalConstraints: const BoxConstraints());

  final bool shortcut;
  late _RenderMenuLayout _layout;

  bool _enabled;
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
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
