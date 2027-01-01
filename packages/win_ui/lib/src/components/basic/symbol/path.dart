import 'dart:ui' show Path;

import 'package:flutter/foundation.dart' show internal;
import 'package:path_parsing/path_parsing.dart' show PathProxy, writeSvgPathDataToPath;

/// 固定图形按需解析一次。只缓存与颜色和尺寸无关的几何路径，不缓存画笔或组件。
/// 仅接受随图标内置的轮廓；返回值供绘制使用，不得再添加点或平移。
@internal
final class IconPath implements PathProxy {
  IconPath._();

  static final _cache = <String, Path>{};

  /// 同一份几何数据仅在首次绘制时解析。
  static Path parse(String source) => _cache.putIfAbsent(source, () {
    final result = IconPath._();
    writeSvgPathDataToPath(source, result);
    return result._path;
  });

  final _path = Path();

  @override
  void moveTo(double x, double y) => _path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => _path.lineTo(x, y);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      _path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => _path.close();
}
