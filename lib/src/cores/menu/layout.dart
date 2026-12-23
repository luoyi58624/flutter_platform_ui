part of 'index.dart';

/// 只测量真实的标题和快捷键，图标、分割线及菜单行不参与宽度探测。
class _MenuLayout extends SingleChildRenderObjectWidget {
  const _MenuLayout({required this.minShortcutWidth, required super.child});

  final double minShortcutWidth;

  @override
  _RenderMenuLayout createRenderObject(BuildContext context) => _RenderMenuLayout(minShortcutWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuLayout renderObject) {
    renderObject.minShortcutWidth = minShortcutWidth;
  }
}

class _RenderMenuLayout extends RenderProxyBox {
  _RenderMenuLayout(this._minShortcutWidth);

  double _minShortcutWidth;
  set minShortcutWidth(double value) {
    if (_minShortcutWidth == value) return;
    _minShortcutWidth = value;
    markNeedsLayout();
  }

  final cells = <_RenderMenuCell>{};

  @override
  void performLayout() {
    var title = 0.0;
    var shortcut = 0.0;
    var fixed = 0.0;
    for (final cell in cells) {
      final width = cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
      if (cell.shortcut) {
        shortcut = max(shortcut, max(_minShortcutWidth, width.ceilToDouble()));
      } else {
        fixed = max(fixed, cell.fixed);
        title = max(title, width + cell.fixed);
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
    child!.layout(constraints.tighten(width: title + shortcut), parentUsesSize: true);
    size = child!.size;
  }
}

class _MenuCell extends SingleChildRenderObjectWidget {
  const _MenuCell({this.shortcut = false, this.fixed = 0, required super.child});

  final bool shortcut;
  final double fixed;

  @override
  _RenderMenuCell createRenderObject(BuildContext context) => _RenderMenuCell(shortcut, fixed);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuCell renderObject) {
    renderObject.fixed = fixed;
  }
}

class _RenderMenuCell extends RenderConstrainedBox {
  _RenderMenuCell(this.shortcut, this._fixed) : super(additionalConstraints: const BoxConstraints());

  final bool shortcut;
  late _RenderMenuLayout _layout;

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
