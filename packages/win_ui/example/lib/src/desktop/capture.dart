import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:win_example/src/ui.dart';

import '../files/store.dart';
import 'session.dart';

/// 捕获边界只挂在示例工作区。游戏栏、锁屏、外层 Navigator 和宿主窗口都不在这棵图层树内。
/// 这里不调用平台截图接口。指针是示例内最后的逻辑坐标，不读取全局光标。
class DesktopCapture extends ChangeNotifier {
  final boundary = GlobalKey(debugLabel: '示例桌面截图范围');
  Offset? pointer;
  Entry? latest;
  String? error;
  bool _busy = false;
  bool _disposed = false;
  bool get busy => _busy;

  /// 取已经完成绘制的帧。整桌与单窗口都限制在 2560 像素以内，图像归调用者释放。
  ui.Image frame(DesktopSession s) {
    if (s.screen.value != .desktop || !s.prefs.gameBar) throw const FileProblem('捕获已关闭。');
    final only = s.device.captureWindow;
    final window = s.windows.active;
    final root = boundary.currentContext?.findRenderObject();
    if (root is! RenderRepaintBoundary || !root.attached || !root.hasSize || root.size.isEmpty) {
      throw const FileProblem('桌面正在准备中，请稍后重试。');
    }
    final ui.Image image;
    final Rect area;
    if (only) {
      if (window == null) throw const FileProblem('请先打开一个窗口，或切换为捕获整个桌面。');
      final snapshot = window.snapshot();
      if (snapshot == null) throw const FileProblem('窗口尚未绘制完成，请稍后重试。');
      image = snapshot;
      area = window.boundsFor(s.workArea).shift(s.workBounds.topLeft);
    } else {
      area = Offset.zero & root.size;
      image = root.toImageSync(pixelRatio: math.min(1, 2560 / root.size.longestSide));
    }
    final point = pointer;
    if (!s.device.capturePointer || point == null || area.isEmpty || !area.contains(point)) return image;
    try {
      return _stamp(image, area, point);
    } finally {
      image.dispose();
    }
  }

  ui.Image _stamp(ui.Image image, Rect area, Offset point) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawImage(image, Offset.zero, Paint())
      ..scale(image.width / area.width, image.height / area.height)
      ..translate(point.dx - area.left, point.dy - area.top);
    final arrow = Path()
      ..moveTo(0, 0)
      ..lineTo(0, 16)
      ..lineTo(4, 12)
      ..lineTo(7.5, 19)
      ..lineTo(10, 17.8)
      ..lineTo(6.7, 11)
      ..lineTo(12, 11)
      ..close();
    canvas
      ..drawPath(arrow, Paint()..color = const Color(0xffffffff))
      ..drawPath(
        arrow,
        Paint()
          ..color = const Color(0xff000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(image.width, image.height);
    } finally {
      picture.dispose();
    }
  }

  /// 保存为当前会话虚拟磁盘中的可撤销 PNG。编码期间切换桌面、锁屏或删除目录都不得写错位置。
  Future<Entry?> save(DesktopSession s) async {
    if (_disposed || busy) return null;
    _busy = true;
    error = null;
    notifyListeners();
    ui.Image? image;
    try {
      final fs = s.files;
      final destination = s.device.captureLocation(fs);
      if (!fs.available(destination) || !destination.writable) throw const FileProblem('捕获位置不可用，请在设置中更换。');
      image = frame(s);
      final time = s.localNow;
      final stamp = FileStore.formatTime(time).replaceAll('/', '-').replaceAll(':', '-').replaceAll('  ', ' ');
      final version = s.started;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (_disposed || s.screen.value != .desktop || !s.prefs.gameBar || s.started != version) return null;
      if (data == null) throw const FileProblem('无法编码此图像。');
      final name = '屏幕截图 $stamp-${time.second.toString().padLeft(2, '0')}.png';
      latest = fs.saveCapture(destination, name, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      if (s.panel.value != .game) s.notice('已保存屏幕截图', latest!.path, source: .photos);
      return latest;
    } on FileProblem catch (e) {
      error = e.message;
    } on Exception {
      error = '无法编码此图像。请降低桌面分辨率后重试。';
    } finally {
      image?.dispose();
      _busy = false;
      if (!_disposed) {
        if (error != null && s.panel.value != .game) s.notice('未能保存截图', error!, source: .photos);
        notifyListeners();
      }
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
