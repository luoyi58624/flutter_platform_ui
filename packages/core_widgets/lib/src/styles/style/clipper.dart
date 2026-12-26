part of 'style.dart';

/// Div 自定义裁剪形状预设集。
abstract class Clipper extends CustomClipper<Path> {
  /// 创建可扩展的视图裁剪器。
  const Clipper();

  /// 三角形。[pointTo] 顶点朝向，对边为底边。
  const factory Clipper.triangle({AxisDirection pointTo}) = _ShapeClipper.triangle;

  /// 箭头形（带方向的指示形）。
  ///
  /// [pointTo] 朝向；[headRatio] 箭头三角段占的比例 `[0, 1]`，剩余为矩形杆部。
  const factory Clipper.arrow({AxisDirection pointTo, double headRatio}) = _ShapeClipper.arrow;

  /// 菱形（4 个边中点连成）。
  const factory Clipper.diamond() = _ShapeClipper.diamond;

  /// 平行四边形。
  ///
  /// [skew] 顶/底两边水平偏移比 `[-1, 1]`：正 = 右倾（顶边右移），负 = 左倾。
  const factory Clipper.parallelogram({double skew}) = _ShapeClipper.parallelogram;

  /// 等腰梯形。
  ///
  /// [topRatio] 顶边相对底边的比例 `[0, 1]`：0 = 三角形，1 = 矩形。
  const factory Clipper.trapezoid({double topRatio}) = _ShapeClipper.trapezoid;

  /// 星形。
  ///
  /// [points] 角数（≥3）；[innerRatio] 内顶点距中心相对外顶点距中心 `[0, 1]`。
  /// 中心 = box 中心，外半径 = `min(borderWidth, height) / 2`。
  const factory Clipper.star({int points, double innerRatio}) = _ShapeClipper.star;

  /// 正多边形（中心对称 n 边形）。
  ///
  /// [sides] 边数（≥3）；[rotation] 起始角偏移（弧度）。
  /// `rotation = 0` 时第一个顶点在右（数学约定），`-π/2` 时在上。
  const factory Clipper.polygon({int sides, double rotation}) = _ShapeClipper.polygon;
}

enum _ClipShape { triangle, arrow, diamond, parallelogram, trapezoid, star, polygon }

class _ShapeClipper extends Clipper {
  const _ShapeClipper._(this.shape, {this.direction = AxisDirection.right, this.count = 0, this.parameter = 0});

  const _ShapeClipper.triangle({AxisDirection pointTo = AxisDirection.up}) : this._(.triangle, direction: pointTo);

  const _ShapeClipper.arrow({AxisDirection pointTo = AxisDirection.right, double headRatio = 0.3})
    : this._(.arrow, direction: pointTo, parameter: headRatio);

  const _ShapeClipper.diamond() : this._(.diamond);

  const _ShapeClipper.parallelogram({double skew = 0.2}) : this._(.parallelogram, parameter: skew);

  const _ShapeClipper.trapezoid({double topRatio = 0.6}) : this._(.trapezoid, parameter: topRatio);

  const _ShapeClipper.star({int points = 5, double innerRatio = 0.4})
    : this._(.star, count: points, parameter: innerRatio);

  const _ShapeClipper.polygon({int sides = 6, double rotation = 0})
    : this._(.polygon, count: sides, parameter: rotation);

  final _ClipShape shape;
  final AxisDirection direction;
  final int count;
  final double parameter;
  static final _unitPaths = Expando<Path>();

  Path _buildUnitPath() {
    final p = parameter.clamp(0.0, 1.0);
    final skew = parameter.clamp(-1.0, 1.0);
    final vertices = switch (shape) {
      _ClipShape.triangle => [const Offset(0, 0), const Offset(1, 0.5), const Offset(0, 1)],
      _ClipShape.arrow => [
        const Offset(0, 1 / 3),
        Offset(1 - p, 1 / 3),
        Offset(1 - p, 0),
        const Offset(1, 0.5),
        Offset(1 - p, 1),
        Offset(1 - p, 2 / 3),
        const Offset(0, 2 / 3),
      ],
      _ClipShape.diamond => [const Offset(0.5, 0), const Offset(1, 0.5), const Offset(0.5, 1), const Offset(0, 0.5)],
      _ClipShape.parallelogram => [
        Offset(math.max(0.0, skew), 0),
        Offset(math.min(1.0, 1 + skew), 0),
        Offset(math.min(1.0, 1 - skew), 1),
        Offset(math.max(0.0, -skew), 1),
      ],
      _ClipShape.trapezoid => [Offset((1 - p) / 2, 0), Offset((1 + p) / 2, 0), const Offset(1, 1), const Offset(0, 1)],
      _ClipShape.star || _ClipShape.polygon => _radialVertices(p),
    };
    return Path()..addPolygon([
      for (final point in vertices)
        if (shape == _ClipShape.triangle || shape == _ClipShape.arrow)
          switch (direction) {
            AxisDirection.right => point,
            AxisDirection.left => Offset(1 - point.dx, point.dy),
            AxisDirection.down => Offset(point.dy, point.dx),
            AxisDirection.up => Offset(point.dy, 1 - point.dx),
          }
        else
          point,
    ], true);
  }

  List<Offset> _radialVertices(double innerRatio) {
    final star = shape == _ClipShape.star;
    final n = math.max(3, count) * (star ? 2 : 1);
    final rotation = star ? -math.pi / 2 : parameter;
    return [
      for (var i = 0; i < n; i++)
        Offset.fromDirection(rotation + i * 2 * math.pi / n, star && i.isOdd ? innerRatio / 2 : 0.5) +
            const Offset(0.5, 0.5),
    ];
  }

  @override
  Path getClip(Size size) {
    final radial = shape == _ClipShape.star || shape == _ClipShape.polygon;
    final w = radial ? size.shortestSide : size.width;
    final h = radial ? size.shortestSide : size.height;
    final matrix = Matrix4.diagonal3Values(w, h, 1)..setTranslationRaw((size.width - w) / 2, (size.height - h) / 2, 0);
    // 缓存单位路径，每次返回新路径，防止调用方修改缓存。
    return (_unitPaths[this] ??= _buildUnitPath()).transform(matrix.storage);
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => this != old;

  @override
  bool operator ==(Object other) =>
      other is _ShapeClipper &&
      (shape, direction, count, parameter) == (other.shape, other.direction, other.count, other.parameter);

  @override
  int get hashCode => Object.hash(shape, direction, count, parameter);
}
