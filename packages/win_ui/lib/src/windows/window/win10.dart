part of 'index.dart';

/// 平面标题栏与 Win10 桌面的紧贴阴影。
extension on _Frame {
  core.Style _win10Title(ControlSkin skin, bool accent, Color paper) => .new(
    bgColor: accent
        ? skin.accent
        : skin.dark
        ? const Color(0xff191919)
        : paper,
  );
  // 经典窗框的投影紧贴边缘，右下略重。拖动与停下时使用同一层，不切换阴影。
  core.BoxShadow _classicShadow(WinWindow window) =>
      core.BoxShadow(color: .new(window.active ? 0x54000000 : 0x29000000), blurRadius: 8, offset: const .new(1.25, 2));
}

/// 桌面窗口贴靠预览的内缩阴影。
extension on _SnapPainter {
  void _shadow(Canvas canvas, Rect rect, double alpha) {
    canvas.save();
    canvas.clipRect(rect, clipOp: .difference, doAntiAlias: false);
    canvas.drawRect(
      rect.shift(const .new(2, 2)),
      Paint()
        ..color = const Color(0xff000000).withValues(alpha: .34 * alpha)
        ..maskFilter = const .blur(.normal, 7.5),
    );
    canvas.restore();
  }
}
