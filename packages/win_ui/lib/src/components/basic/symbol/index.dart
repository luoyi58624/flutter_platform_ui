import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// 桌面、导航与常用文件命令。使用统一的 16 格笔画，不要求设备安装图标字体。
enum WinSymbol {
  windows,
  search,
  taskView,
  menu,
  more,
  settings,
  power,
  person,
  people,
  home,
  monitor,
  bell,
  calendar,
  clock,
  wifi,
  ethernet,
  battery,
  volume,
  mute,
  message,
  shield,
  lock,
  eye,
  pin,
  unpin,
  left,
  right,
  up,
  down,
  back,
  forward,
  parent,
  refresh,
  sync,
  close,
  add,
  remove,
  check,
  maximize,
  restore,
  document,
  folder,
  newFolder,
  download,
  upload,
  delete,
  backspace,
  copy,
  cut,
  paste,
  rename,
  edit,
  undo,
  redo,
  share,
  list,
  tiles,
  details,
  preview,
  picture,
  print,
  info,
  warning,
  success,
  error,
  help,
  globe,
  mail,
  keyboard,
  bluetooth,
  airplane,
  moon,
  sun,
  phone,
  gamepad,
  accessibility,
  palette,
  update,
  language,
  drive,
  terminal,
  calculator,
  graph,
  play,
  pause,
  stop,
  favorite,
  recent,
  laptop,
  devices,
  personalize,
  apps,
  timeLanguage,
  gaming,
  easeOfAccess,
  tablet,
  mouse,
  pointer,
  microphone,
  camera,
  projection,
  remote,
  link,
  unplug,
  expand,
  contract,
  brightness,
  zoomIn,
  zoomOut,
  rotate,
  save,
  saveAs,
  trash,
  desktop,
  sliders,
  headset,
  speaker,
  panorama,
}

/// 平台无关的 Windows 线性图标。默认继承 [IconTheme] 的颜色。
class const WinIcon(
  final WinSymbol symbol, {
  super.key,
  final double size = 16,
  final Color? color,
  final String? semanticLabel,
}) extends StatelessWidget {
  /// 显式颜色优先。菜单可单独指定图标色，普通命令则随所在行的前景和禁用状态。
  Color effectiveColor(BuildContext context) {
    if (color != null) return color!;
    final scope = Div.maybeOf(context);
    return scope?.getVar<Color>(WinIcon) ?? scope?.textStyle.color ?? const .new(0xff161616);
  }

  @override
  Widget build(BuildContext context) {
    final icon = CustomPaint(size: .square(size), painter: _SymbolPainter(symbol, effectiveColor(context)));
    return semanticLabel == null
        ? icon
        : Div(
            semantics: .new(image: true, label: semanticLabel),
            child: icon,
          );
  }
}

/// 坐标正好落在半像素上的水平和垂直笔画在 100% 缩放时保持锐利。
class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.symbol, this.color);
  final WinSymbol symbol;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    if (d <= 0) return;
    canvas.translate((size.width - d) / 2, (size.height - d) / 2);
    canvas.scale(d / 16);
    final ink = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..strokeWidth = d < 14 ? 1.2 : 1
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    void line(double x, double y, double u, double v) => canvas.drawLine(Offset(x, y), Offset(u, v), stroke);
    void rect(double x, double y, double w, double h, {bool fill = false}) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), fill ? ink : stroke);
    void circle(double x, double y, double r, {bool fill = false}) =>
        canvas.drawCircle(Offset(x, y), r, fill ? ink : stroke);
    void path(List<double> pts, {bool fill = false, bool close = false}) {
      final p = Path()..moveTo(pts[0], pts[1]);
      for (var i = 2; i < pts.length; i += 2) {
        p.lineTo(pts[i], pts[i + 1]);
      }
      if (close) p.close();
      canvas.drawPath(p, fill ? ink : stroke);
    }

    void arc(double x, double y, double r, double start, double sweep) => canvas.drawArc(
      Rect.fromCircle(center: Offset(x, y), radius: r),
      start * math.pi,
      sweep * math.pi,
      false,
      stroke,
    );
    void rotate(double angle) {
      canvas.translate(8, 8);
      canvas.rotate(math.pi * angle);
      canvas.translate(-8, -8);
    }

    void person(double x, double y, double radius) {
      circle(x, y, radius);
      arc(x, y + radius * 3.2, radius * 1.86, 1, 1);
    }

    void monitor() {
      rect(.5, 1.5, 15, 10);
      line(8, 12, 8, 14.5);
      line(4, 14.5, 12, 14.5);
    }

    switch (symbol) {
      case .laptop:
        rect(2.5, 2.5, 11, 9);
        path([2.5, 11.5, .5, 13.5, 15.5, 13.5, 13.5, 11.5]);
      case .devices:
        rect(.5, 1.5, 5, 13);
        circle(3, 4.5, 1.1);
        circle(3, 11, 1.6);
        rect(7.5, 8.5, 8, 6);
        for (final x in [9.0, 11.0, 13.0]) {
          line(x, 10.5, x + 1, 10.5);
        }
        line(10, 12.5, 13, 12.5);
        rect(10.5, 1.5, 3, 5);
        line(12, 1.5, 12, 3.5);
      case .personalize:
        path([4, 10.5, .5, 10.5, .5, .5, 15.5, .5, 15.5, 10.5, 9, 10.5]);
        line(8, 11.5, 8, 13.5);
        line(6, 13.5, 12.5, 13.5);
        path([4.7, 9.7, 11.8, 3, 13.5, 4.7, 6.5, 11.4], close: true);
        canvas.drawPath(
          Path()
            ..moveTo(4.7, 11.5)
            ..cubicTo(1, 11.5, 3, 13, .5, 15.2)
            ..quadraticBezierTo(5, 15.5, 5, 12.4)
            ..close(),
          ink,
        );
      case .apps:
        for (final y in [1.5, 6.5, 11.5]) {
          rect(.5, y, 3, 3);
          line(5.5, y + 1, 15.5, y + 1);
          line(5.5, y + 3, 12, y + 3);
        }
      case .timeLanguage:
        circle(5.5, 5.5, 4.8);
        path([5.5, 2, 5.5, 5.5, 8, 5.5]);
        path([8.4, 15.6, 12, 6.5, 15.5, 15.6]);
        line(9.5, 12.5, 14.5, 12.5);
      case .gaming:
        circle(8, 8, 7.4);
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 13)
            ..quadraticBezierTo(5.5, 5, 12.6, 2.4)
            ..moveTo(13.5, 13)
            ..quadraticBezierTo(10.5, 5, 3.4, 2.4),
          stroke,
        );
      case .easeOfAccess:
        for (var i = 0; i < 7; i++) {
          arc(8, 8, 6.8, .78 + i * .22, .17);
        }
        path([10, 12.5, 13, 12.5, 13, 9.5]);
        line(12.5, 12.1, 7.5, 7.1);
        line(7.5, 7.5, 7.5, 12);
        circle(7.5, 4, .9, fill: true);
      case .tablet:
        rect(.5, 2.5, 15, 11);
        line(2.5, 3, 2.5, 13);
        circle(14, 8, .55, fill: true);
      case .mouse:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTRB(3.5, .5, 12.5, 15.5), const Radius.circular(4.5)),
          stroke,
        );
        line(8, 3, 8, 6);
        line(3.5, 7.5, 12.5, 7.5);
      case .pointer:
        path([2, .8, 13, 9.5, 8, 9.5, 10.5, 14.5, 8.3, 15.5, 5.7, 10.5, 2, 14], close: true);
      case .microphone:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTRB(5.5, .5, 10.5, 9.5), const Radius.circular(3)),
          stroke,
        );
        arc(8, 7, 5.5, 0, 1);
        line(8, 12.5, 8, 15.5);
        line(4.5, 15.5, 11.5, 15.5);
      case .camera:
        path([.5, 4.5, 4, 4.5, 5.5, 2.5, 10.5, 2.5, 12, 4.5, 15.5, 4.5, 15.5, 13.5, .5, 13.5], close: true);
        circle(8, 8.5, 3);
        circle(13.6, 6.5, .65, fill: true);
      case .projection:
        path([.5, 8, .5, 1.5, 15.5, 1.5, 15.5, 12.5, 8.5, 12.5]);
        for (final r in [1.5, 4.0, 6.5]) {
          arc(.5, 15, r, 1.5, .5);
        }
      case .remote:
        rect(.5, 1.5, 15, 11);
        line(4.5, 14.5, 11.5, 14.5);
        path([5.5, 3, 3, 5.5, 5.5, 8]);
        line(3, 5.5, 10, 5.5);
        path([10.5, 6, 13, 8.5, 10.5, 11]);
        line(13, 8.5, 6, 8.5);
      case .link:
      case .unplug:
        rotate(-.25);
        for (var i = 0; i < 2; i++) {
          arc(2.5, 8, 2.9, .5, 1);
          path([2.5, 5.1, 6, 5.1, 6, 6.5]);
          path([2.5, 10.9, 6, 10.9, 6, 9.5]);
          rotate(1);
        }
        if (symbol == .link) {
          line(4, 8, 12, 8);
        } else {
          line(8, 2, 8, 14);
        }
      case .expand:
      case .contract:
        for (var i = 0; i < 2; i++) {
          final edge = symbol == .expand ? 15.5 : 9.5;
          final end = symbol == .expand ? 9.5 : 15.5;
          path([edge, 16 - end, edge, 16 - edge, end, 16 - edge]);
          line(9.5, 6.5, 15.5, .5);
          rotate(1);
        }
      case .brightness:
        circle(8, 8, 4);
        canvas.drawArc(const Rect.fromLTRB(4, 4, 12, 12), math.pi / 2, math.pi, true, ink);
        for (var i = 0; i < 8; i++) {
          line(8, 0, 8, 2.5);
          rotate(.25);
        }
      case .zoomIn:
      case .zoomOut:
        circle(6.5, 6.5, 5.8);
        line(10.5, 10.5, 15.5, 15.5);
        line(3.5, 6.5, 9.5, 6.5);
        if (symbol == .zoomIn) line(6.5, 3.5, 6.5, 9.5);
      case .rotate:
        rect(.5, 7.5, 8, 8);
        arc(8.5, 7.5, 6.7, 1.23, .98);
        path([10.5, 8, 14.3, 11, 15.5, 6]);
      case .save:
      case .saveAs:
        if (symbol == .save) {
          path([.5, .5, 12, .5, 15.5, 4, 15.5, 15.5, .5, 15.5], close: true);
          rect(3.5, 8.5, 9, 7);
        } else {
          path([6, 15.5, .5, 15.5, .5, .5, 12, .5, 15.5, 4, 15.5, 5]);
          path([7.5, 15.5, 8.2, 12.7, 13.5, 7.4, 15.5, 9.5, 10.1, 15], close: true);
          path([3.5, 15, 3.5, 8.5, 9, 8.5]);
        }
        rect(3.5, .5, 7, 5);
        line(8.5, 1, 8.5, 5);
      case .trash:
        path([2.5, 3.5, 3.5, 15.5, 12.5, 15.5, 13.5, 3.5]);
        line(1, 3.5, 15, 3.5);
        rect(5.5, .5, 5, 3);
        for (final x in [6.5, 9.5]) {
          line(x, 6, x, 13);
        }
      case .desktop:
        rect(.5, 2.5, 15, 11);
        line(.5, 11.5, 15.5, 11.5);
        rect(2, 4, 2, 2, fill: true);
        rect(2, 7.5, 2, 2, fill: true);
      case .sliders:
        for (final (x, y) in const [(2.5, 10.0), (8.5, 5.0), (14.5, 8.0)]) {
          line(x, 0, x, y - 1.5);
          line(x, y + 1.5, x, 16);
          circle(x, y, 1.5);
        }
      case .headset:
        arc(8, 8, 6.5, 1, 1);
        rect(1.5, 8, 3, 5.5);
        rect(11.5, 8, 3, 5.5);
        line(8, 15.5, 13, 15.5);
      case .speaker:
        rect(2.5, .5, 11, 15);
        circle(8, 4, 1.5);
        circle(8, 10.5, 3.3);
        circle(8, 10.5, 1.3, fill: true);
      case .panorama:
        rect(.5, 3.5, 15, 9);
        path([1, 11, 5, 7, 9, 11, 12, 8, 15, 11]);
        circle(9.5, 6, 1);
      case .windows:
        for (final x in [0.0, 8.5]) {
          for (final y in [0.0, 8.5]) {
            rect(x, y, 7.5, 7.5, fill: true);
          }
        }
      case .search:
        circle(9.6, 6.4, 5.35);
        line(.5, 15.5, 5.85, 10.15);
      case .taskView:
        rect(2.5, 3.5, 11, 9);
        line(.5, 3, .5, 13);
        line(15.5, 3, 15.5, 13);
        line(3, 6.5, 13, 6.5);
      case .menu:
        for (final y in [3.5, 8.5, 13.5]) {
          line(0, y, 16, y);
        }
      case .more:
        for (final x in [2.5, 8.0, 13.5]) {
          circle(x, 8, 1.1, fill: true);
        }
      case .settings:
        final gear = Path();
        for (var i = 0; i < 8; i++) {
          for (final (a, r) in const [(-.5, 5.65), (-.255, 6.05), (-.18, 7.55), (.18, 7.55), (.255, 6.05)]) {
            final angle = (i + a) * math.pi / 4;
            final x = 8 + math.cos(angle) * r, y = 8 + math.sin(angle) * r;
            if (i == 0 && a == -.5) {
              gear.moveTo(x, y);
            } else {
              gear.lineTo(x, y);
            }
          }
        }
        gear.close();
        canvas.drawPath(gear, stroke);
        circle(8, 8, 2.6);
      case .power:
        arc(8, 9, 6.25, -.34, 1.68);
        line(8, .25, 8, 8.5);
      case .person:
        person(8, 4.5, 3.3);
      case .people:
        person(5.6, 5.5, 2.55);
        arc(10.3, 4, 2.6, 1.3, 1.23);
        arc(10.3, 12, 4.7, 1.43, .57);
      case .home:
        path([.35, 8, 8, .5, 15.65, 8]);
        path([2.5, 6, 2.5, 15.5, 6.5, 15.5, 6.5, 10, 9.5, 10, 9.5, 15.5, 13.5, 15.5, 13.5, 6]);
      case .monitor:
        monitor();
      case .bell:
        final bell = Path()
          ..moveTo(1, 12.5)
          ..quadraticBezierTo(3.5, 11, 3.5, 8)
          ..lineTo(3.5, 6)
          ..arcToPoint(const Offset(12.5, 6), radius: const Radius.circular(4.5))
          ..lineTo(12.5, 8)
          ..quadraticBezierTo(12.5, 11, 15, 12.5)
          ..close();
        canvas.drawPath(bell, stroke);
        line(8, 0, 8, 1.5);
        arc(8, 13, 2, 0, 1);
      case .calendar:
        rect(1.5, 2.5, 13, 13);
        line(2, 5.5, 14, 5.5);
        line(4.5, 0, 4.5, 4);
        line(11.5, 0, 11.5, 4);
        for (final x in [4.0, 7.25, 10.5]) {
          rect(x, 8, 1.5, 1.5, fill: true);
          rect(x, 11, 1.5, 1.5, fill: true);
        }
      case .clock:
      case .recent:
        circle(8, 8, 7);
        path([8, 3, 8, 8.2, 11.3, 10.4]);
      case .wifi:
        for (final r in [4.0, 7.4, 10.8]) {
          arc(8, 13.5, r, 1.25, .5);
        }
        circle(8, 13, 1.2, fill: true);
      case .ethernet:
        path([8, 11.5, .5, 11.5, .5, 1.5, 15.5, 1.5, 15.5, 8]);
        path([5, 12, 5, 14.5, 8, 14.5]);
        path([10, 9.5, 15, 9.5, 15, 12.7, 14, 12.7, 14, 14.5, 11, 14.5, 11, 12.7, 10, 12.7], close: true);
      case .battery:
        rect(.5, 4.5, 13, 7);
        rect(2, 6, 9, 4, fill: true);
        rect(14.5, 6.5, 1.5, 3, fill: true);
      case .volume:
      case .mute:
        path([.5, 5.5, 3, 5.5, 7, .95, 7, 15.05, 3, 10.5, .5, 10.5], close: true);
        if (symbol == .volume) {
          for (final r in [3.0, 5.7, 8.4]) {
            arc(7, 8, r, -.23, .46);
          }
        } else {
          line(10, 5.5, 15.5, 11);
          line(10, 11, 15.5, 5.5);
        }
      case .message:
        path([.5, 1.5, 15.5, 1.5, 15.5, 12.5, 11, 12.5, 8, 15.5, 5, 12.5, .5, 12.5], close: true);
      case .shield:
        canvas.drawPath(
          Path()
            ..moveTo(8, .75)
            ..lineTo(14.5, 3)
            ..lineTo(14.5, 6)
            ..quadraticBezierTo(14.5, 12, 8, 15.4)
            ..quadraticBezierTo(1.5, 12, 1.5, 6)
            ..lineTo(1.5, 3)
            ..close(),
          stroke,
        );
        path([4.5, 7.5, 7, 10, 11.5, 5.5]);
      case .lock:
        rect(2.5, 6.5, 11, 9);
        arc(8, 4.2, 3.6, 1, 1);
        line(4.4, 4.2, 4.4, 6.5);
        line(11.6, 4.2, 11.6, 6.5);
        line(8, 10, 8, 12.5);
      case .eye:
        canvas.drawPath(
          Path()
            ..moveTo(.4, 8)
            ..quadraticBezierTo(8, -1, 15.6, 8)
            ..quadraticBezierTo(8, 17, .4, 8),
          stroke,
        );
        circle(8, 8, 2.5);
      case .pin:
      case .unpin:
        path([5.8, 4.6, 11, .5, 15.5, 5, 11.3, 10.2, 11.4, 13.6, 2.4, 4.6], close: true);
        line(6.9, 9.1, .6, 15.4);
        if (symbol == .unpin) line(.5, .5, 15.5, 15.5);
      case .left:
      case .right:
      case .up:
      case .down:
        rotate(switch (symbol) {
          .right => 0,
          .up => -.5,
          .left => 1,
          _ => .5,
        });
        path([5, 2, 11, 8, 5, 14]);
      case .back:
      case .forward:
      case .parent:
      case .download:
      case .upload:
        rotate(switch (symbol) {
          .back => 1,
          .parent || .upload => -.5,
          .download => .5,
          _ => 0,
        });
        line(1, 8.5, 14.5, 8.5);
        path([8.25, 2.25, 14.5, 8.5, 8.25, 14.75]);
        if (symbol == .download || symbol == .upload) line(15.5, .5, 15.5, 15.5);
      case .refresh:
        arc(8, 8, 6.7, -.06, 1.8);
        path([8, 3.5, 13, 3.5, 13, .1]);
      case .sync:
      case .update:
        for (var i = 0; i < 2; i++) {
          arc(8, 8, 6.75, 1.01, .77);
          path([8, 3.5, 13.5, 3.5, 13.5, .1]);
          rotate(1);
        }
      case .close:
        line(2, 2, 14, 14);
        line(2, 14, 14, 2);
      case .add:
      case .remove:
        line(1, 8, 15, 8);
        if (symbol == .add) line(8, 1, 8, 15);
      case .check:
        path([.8, 8.5, 5.4, 13, 15.2, 3]);
      case .maximize:
        rect(1.5, 1.5, 13, 13);
      case .restore:
        rect(1.5, 4.5, 10, 10);
        path([4.5, 4.5, 4.5, 1.5, 14.5, 1.5, 14.5, 11.5, 11.5, 11.5]);
      case .document:
        path([2.5, .5, 9.5, .5, 13.5, 4.5, 13.5, 15.5, 2.5, 15.5], close: true);
        path([9.5, .5, 9.5, 4.5, 13.5, 4.5]);
        line(5, 8.5, 11, 8.5);
        line(5, 11.5, 10, 11.5);
      case .folder:
      case .newFolder:
        path([.5, 14.5, .5, 2.5, 6, 2.5, 8, 4.5, 15.5, 4.5, 15.5, 14.5], close: true);
        line(1, 6.5, 15, 6.5);
        if (symbol == .newFolder) {
          line(8, 8, 8, 13);
          line(5.5, 10.5, 10.5, 10.5);
        }
      case .backspace:
        path([.6, 8, 5.5, 2.8, 15.3, 2.8, 15.3, 13.2, 5.5, 13.2], close: true);
        line(7.4, 5.8, 11.8, 10.2);
        line(7.4, 10.2, 11.8, 5.8);
      case .delete:
        path([3, 3.5, 4, 15.5, 12, 15.5, 13, 3.5]);
        line(1, 3.5, 15, 3.5);
        path([6, 3, 6, 1, 10, 1, 10, 3]);
        line(6.5, 6, 6.5, 13);
        line(9.5, 6, 9.5, 13);
      case .copy:
        rect(5.5, 4.5, 9, 11);
        path([3, 11.5, 1.5, 11.5, 1.5, .5, 10.5, .5, 10.5, 2.5]);
      case .cut:
        circle(4.3, 12.7, 2.55);
        circle(11.7, 12.7, 2.55);
        line(5.6, 10.5, 13, .6);
        line(10.4, 10.5, 3, .6);
      case .paste:
        rect(5.5, .5, 5, 3);
        path([5, 2, 2, 2, 2, 15.5, 14, 15.5, 14, 2, 11, 2]);
        line(5, 7.5, 11, 7.5);
        line(5, 10.5, 11, 10.5);
      case .rename:
        rect(.5, 4.5, 15, 7);
        line(8.5, .5, 8.5, 15.5);
        line(6, .5, 11, .5);
        line(6, 15.5, 11, 15.5);
      case .edit:
        path([1, 15, 2, 11, 12, .9, 15.1, 4, 5, 14], close: true);
        line(10, 3, 13, 6);
      case .undo:
      case .redo:
        if (symbol == .redo) {
          canvas.translate(16, 0);
          canvas.scale(-1, 1);
        }
        path([6.5, 1.25, 1.25, 6.5, 6.5, 11.75]);
        canvas.drawPath(
          Path()
            ..moveTo(1.5, 6.5)
            ..lineTo(9, 6.5)
            ..quadraticBezierTo(15, 6.5, 15, 14),
          stroke,
        );
      case .share:
        path([6, 2.5, .5, 2.5, .5, 15.5, 13.5, 15.5, 13.5, 10]);
        path([9, .7, 15.3, .7, 15.3, 7]);
        line(6, 10, 15, .9);
      case .list:
      case .details:
        for (final y in [3.5, 8.0, 12.5]) {
          line(.5, y, 3, y);
          line(5, y, 15.5, y);
          if (symbol == .details) line(10, y - .5, 10, y + .5);
        }
      case .tiles:
        for (final x in [1.5, 9.5]) {
          for (final y in [1.5, 9.5]) {
            rect(x, y, 5, 5);
          }
        }
      case .preview:
        rect(.5, 2.5, 15, 11);
        line(10.5, 3, 10.5, 13);
        line(2, 5.5, 8.5, 5.5);
        line(2, 8.5, 8.5, 8.5);
      case .picture:
        rect(.5, 1.5, 15, 13);
        circle(5, 5.5, 1.7);
        path([.5, 13, 5, 9, 8, 11, 12, 6.5, 15.5, 10]);
      case .print:
        rect(3.5, 9.5, 9, 6);
        path([3.5, 12.5, .5, 12.5, .5, 5.5, 15.5, 5.5, 15.5, 12.5, 12.5, 12.5]);
        path([3.5, 5.5, 3.5, .5, 12.5, .5, 12.5, 5.5]);
      case .warning:
        path([8, .9, 15.5, 14.6, .5, 14.6], close: true);
        line(8, 5.6, 8, 9.7);
        circle(8, 12.1, .77, fill: true);
      case .success:
        circle(8, 8, 7.35);
        path([4, 8, 6.7, 10.8, 12.1, 5.3]);
      case .error:
        circle(8, 8, 7.35);
        line(5.3, 5.3, 10.7, 10.7);
        line(10.7, 5.3, 5.3, 10.7);
      case .info:
      case .help:
        circle(8, 8, 7.3);
        if (symbol == .info) {
          circle(8, 4.5, .85, fill: true);
          line(8, 7, 8, 12.5);
        } else {
          arc(8, 6, 2.2, 1, 1.9);
          line(10, 6.6, 8, 9);
          line(8, 9, 8, 10);
          circle(8, 12, .7, fill: true);
        }
      case .globe:
        circle(8, 8, 7.4);
        canvas.drawOval(const Rect.fromLTRB(4.5, .6, 11.5, 15.4), stroke);
        line(.5, 8, 15.5, 8);
        line(2, 4.5, 14, 4.5);
        line(2, 11.5, 14, 11.5);
      case .mail:
        rect(.5, 2.5, 15, 11);
        path([1, 3, 8, 9, 15, 3]);
      case .keyboard:
        rect(.5, 3.5, 15, 9);
        for (final y in [5.5, 8.0]) {
          for (var x = 2.0; x <= 13; x += 2.6) {
            line(x, y, x + 1.5, y);
          }
        }
        line(4, 10.5, 12, 10.5);
      case .bluetooth:
        path([3, 3.5, 12.5, 12, 8.5, 15.5, 8.5, .5, 12.5, 4, 3, 12.5]);
      case .airplane:
        path([
          7,
          6,
          7,
          2,
          8,
          .5,
          9,
          2,
          9,
          6,
          15.5,
          10,
          15.5,
          11,
          9,
          9.5,
          9,
          13,
          11,
          15,
          8,
          14.5,
          5,
          15,
          7,
          13,
          7,
          9.5,
          .5,
          11,
          .5,
          10,
        ], close: true);
      case .moon:
        canvas.drawPath(
          Path()
            ..moveTo(6, 1.4)
            ..arcToPoint(const Offset(14.7, 10.5), radius: const Radius.circular(7.1), clockwise: false)
            ..arcToPoint(const Offset(6, 1.4), radius: const Radius.circular(7.1), largeArc: true),
          stroke,
        );
      case .sun:
        circle(8, 8, 4);
        for (var i = 0; i < 8; i++) {
          line(8, 0, 8, 2);
          rotate(.25);
        }
      case .phone:
        rect(4, .5, 8, 15);
        line(6, 13.5, 10, 13.5);
      case .gamepad:
        final body = Path()
          ..moveTo(5, 3.5)
          ..lineTo(11, 3.5)
          ..quadraticBezierTo(14, 1.5, 15.5, 12)
          ..quadraticBezierTo(15, 15, 11, 11)
          ..lineTo(5, 11)
          ..quadraticBezierTo(1, 15, .5, 12)
          ..quadraticBezierTo(2, 1.5, 5, 3.5);
        canvas.drawPath(body, stroke);
        line(4.5, 5, 4.5, 9);
        line(2.5, 7, 6.5, 7);
        circle(10.5, 8, .8, fill: true);
        circle(12.5, 6, .8, fill: true);
      case .accessibility:
        circle(8, 2.5, 1.8);
        path([1, 5, 8, 6, 15, 5]);
        line(8, 6, 8, 10);
        path([4, 15.5, 8, 10, 12, 15.5]);
      case .palette:
        canvas.drawPath(
          Path()
            ..moveTo(8, .75)
            ..cubicTo(-1, .75, -2, 13, 7, 15)
            ..cubicTo(12, 16, 7, 10, 12, 10)
            ..cubicTo(18, 10, 16, .75, 8, .75),
          stroke,
        );
        for (final (x, y) in const [(4.0, 6.0), (7.5, 4.0), (11.5, 5.0), (4.0, 9.5)]) {
          circle(x, y, 1, fill: true);
        }
      case .language:
        path([7.5, 15, 11, 6, 14.5, 15]);
        line(9, 12, 13, 12);
        line(5, 0, 5, 3);
        line(0, 3.5, 10, 3.5);
        canvas.drawPath(
          Path()
            ..moveTo(8, 4)
            ..quadraticBezierTo(7, 10, 1, 13)
            ..moveTo(2, 5)
            ..quadraticBezierTo(3, 9, 7, 11),
          stroke,
        );
      case .drive:
        path([.5, 10.5, 3.5, 3.5, 12.5, 3.5, 15.5, 10.5]);
        rect(.5, 10.5, 15, 3);
        line(11, 12, 14, 12);
      case .terminal:
        rect(.5, 2.5, 15, 11);
        path([3, 5.5, 6, 8, 3, 10.5]);
        line(7, 10.5, 12, 10.5);
      case .calculator:
        rect(2.5, .5, 11, 15);
        rect(4.5, 2.5, 7, 3);
        for (final x in [5.0, 8.0, 11.0]) {
          for (final y in [8.0, 10.5, 13.0]) {
            circle(x, y, .7, fill: true);
          }
        }
      case .graph:
        rect(.5, 1.5, 15, 13);
        path([1, 10, 4, 9, 6, 4, 9, 12, 12, 7, 15, 7]);
      case .play:
        path([3, 1, 14, 8, 3, 15], close: true);
      case .pause:
        rect(4, 1, 2, 14, fill: true);
        rect(10, 1, 2, 14, fill: true);
      case .stop:
        rect(2, 2, 12, 12, fill: true);
      case .favorite:
        path([
          8,
          .75,
          10.3,
          5.5,
          15.3,
          6.2,
          11.6,
          10,
          12.6,
          15,
          8,
          12.5,
          3.4,
          15,
          4.4,
          10,
          .7,
          6.2,
          5.7,
          5.5,
        ], close: true);
    }
  }

  @override
  bool shouldRepaint(_SymbolPainter oldDelegate) => symbol != oldDelegate.symbol || color != oldDelegate.color;
}
