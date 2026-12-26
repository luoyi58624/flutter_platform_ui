part of 'style.dart';

/// [Transform] 的来源函数标记，供 [Transform.lerp] 走 CSS 函数插值口径。
///
/// CSS 对同类 transform 函数按参数插值（rotate 插角度、skew 插角度），只有
/// 函数不兼容时才退化到矩阵插值；纯矩阵插值表达不了 ≥180° 的旋转（元素过零
/// 塌缩），0→2π 更是首尾同矩阵直接静止。构造时把函数种类与原始参数留档，
/// lerp 端点同类即可按参数插值。
enum _TransformFn {
  /// 手写矩阵 / perspective / 无法归类：只能矩阵插值。
  matrix,

  /// identity：作为任意函数的中性端点参与插值。
  identity,

  /// translate3d(x, y, z)：参数 a/b/c。
  translate,

  /// scale3d(x, y, z)：参数 a/b/c。
  scale,

  /// rotate3d(axisX, axisY, axisZ, angle)：参数 a/b/c 为归一化轴，d 为弧度。
  rotate,

  /// skew(xRadians, yRadians)：参数 a/b。
  skew,
}

/// 来源函数的四个参数，按同一条记录传递。
typedef _TransformParameters = (double, double, double, double);

/// 视觉变换表达式。
///
/// 用于 `Style(transform: ...)`，支持 CSS transform 便捷构造和点简写
/// `const .scale(...)` / `const .translate(...)`。内部渲染时会转换为 [Matrix4]，
/// 并与 `transformOrigin` 或 [origin] 一起组成最终 paint / hit-test 矩阵。
@immutable
final class Transform {
  /// 矩阵与来源参数分开保存，旋转过渡保留原始角度。
  const Transform._data(this._matrix, this.origin, this._fn, this._parameters);

  /// 创建 CSS `matrix(a, b, c, d, tx, ty)` 二维矩阵变换。
  const Transform.matrix(double a, double b, double c, double d, double tx, double ty, {AlignmentGeometry? origin})
    : this._data((a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1), origin, .matrix, (0, 0, 0, 0));

  /// 创建 CSS `matrix3d(...)` 三维矩阵变换。
  const Transform.matrix3d(
    double m00,
    double m01,
    double m02,
    double m03,
    double m10,
    double m11,
    double m12,
    double m13,
    double m20,
    double m21,
    double m22,
    double m23,
    double m30,
    double m31,
    double m32,
    double m33, {
    AlignmentGeometry? origin,
  }) : this._data(
         (m00, m01, m02, m03, m10, m11, m12, m13, m20, m21, m22, m23, m30, m31, m32, m33),
         origin,
         .matrix,
         (0, 0, 0, 0),
       );

  /// 创建 identity 变换。
  const Transform.identity()
    : this._data((1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1), null, .identity, (0, 0, 0, 0));

  /// 创建 CSS `translate(x[, y[, z]])` 平移变换。
  const Transform.translate(double x, [double? y, double? z]) : this.translate3d(x, y ?? 0.0, z ?? 0.0);

  /// 创建 CSS `translateX(x)` 平移变换。
  const Transform.translateX(double x) : this.translate3d(x, 0.0, 0.0);

  /// 创建 CSS `translateY(y)` 平移变换。
  const Transform.translateY(double y) : this.translate3d(0.0, y, 0.0);

  /// 创建 CSS `translateZ(z)` 平移变换。
  const Transform.translateZ(double z) : this.translate3d(0.0, 0.0, z);

  /// 创建 CSS `translate3d(x, y, z)` 平移变换。
  const Transform.translate3d(double x, double y, double z)
    : this._data((1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1), null, .translate, (x, y, z, 0));

  /// 创建 CSS `scale(x[, y[, z]])` 缩放变换。
  ///
  /// 只传 [x] 时 x/y 轴同缩放；传 [y] 时分别表示 x/y 轴缩放；传 [z] 时
  /// 同时写入 Matrix4 的 z 轴缩放分量。需要设置原点时使用 `.alignment(...)`
  /// 链式设置。
  const Transform.scale(double x, [double? y, double? z]) : this.scale3d(x, y ?? x, z ?? 1.0);

  /// 创建 CSS `scaleX(x)` 缩放变换。
  const Transform.scaleX(double x) : this.scale3d(x, 1.0, 1.0);

  /// 创建 CSS `scaleY(y)` 缩放变换。
  const Transform.scaleY(double y) : this.scale3d(1.0, y, 1.0);

  /// 创建 CSS `scaleZ(z)` 缩放变换。
  const Transform.scaleZ(double z) : this.scale3d(1.0, 1.0, z);

  /// 创建 CSS `scale3d(x, y, z)` 缩放变换。
  const Transform.scale3d(double x, double y, double z)
    : this._data((x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1), null, .scale, (x, y, z, 0));

  /// 创建 CSS `rotate(angle)` / `rotateZ(angle)` 旋转变换，角度单位为弧度。
  factory Transform.rotate(double radians) {
    return Transform.rotateZ(radians);
  }

  /// 创建 CSS `rotateX(angle)` 旋转变换，角度单位为弧度。
  factory Transform.rotateX(double radians) => Transform.rotate3d(1, 0, 0, radians);

  /// 创建 CSS `rotateY(angle)` 旋转变换，角度单位为弧度。
  factory Transform.rotateY(double radians) => Transform.rotate3d(0, 1, 0, radians);

  /// 创建 CSS `rotateZ(angle)` 旋转变换，角度单位为弧度。
  factory Transform.rotateZ(double radians) => Transform.rotate3d(0, 0, 1, radians);

  /// 创建 CSS `rotate3d(x, y, z, angle)` 旋转变换，角度单位为弧度。
  factory Transform.rotate3d(double x, double y, double z, double radians) {
    final length = math.sqrt(x * x + y * y + z * z);
    // < 1e-12：除以极小 length 会让 nx/ny/nz 变成 ±Inf / NaN，污染后续矩阵分量
    if (length < 1e-12) return const Transform.identity();
    final nx = x / length;
    final ny = y / length;
    final nz = z / length;
    final c = math.cos(radians);
    final s = math.sin(radians);
    final oneMinusC = 1.0 - c;
    return Transform._data(
      (
        c + nx * nx * oneMinusC,
        ny * nx * oneMinusC + nz * s,
        nz * nx * oneMinusC - ny * s,
        0,
        nx * ny * oneMinusC - nz * s,
        c + ny * ny * oneMinusC,
        nz * ny * oneMinusC + nx * s,
        0,
        nx * nz * oneMinusC + ny * s,
        ny * nz * oneMinusC - nx * s,
        c + nz * nz * oneMinusC,
        0,
        0,
        0,
        0,
        1,
      ),
      null,
      .rotate,
      (nx, ny, nz, radians),
    );
  }

  /// 创建 CSS `skew(xAngle[, yAngle])` 倾斜变换，角度单位为弧度。
  factory Transform.skew(double xRadians, [double yRadians = 0.0]) {
    return Transform._data(
      (1, math.tan(yRadians), 0, 0, math.tan(xRadians), 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1),
      null,
      .skew,
      (xRadians, yRadians, 0, 0),
    );
  }

  /// 创建 CSS `skewX(angle)` 倾斜变换，角度单位为弧度。
  factory Transform.skewX(double radians) {
    return Transform.skew(radians);
  }

  /// 创建 CSS `skewY(angle)` 倾斜变换，角度单位为弧度。
  factory Transform.skewY(double radians) {
    return Transform.skew(0.0, radians);
  }

  /// 创建 CSS `perspective(depth)` 透视变换。
  const Transform.perspective(double depth) : this.matrix3d(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, -1.0 / depth, 0, 0, 0, 1);

  /// 从 [Matrix4] 的完整 4x4 分量创建变换。
  ///
  /// 读取 `Matrix4.storage` 的 16 个分量，避免丢失 3D / perspective 信息。
  factory Transform.matrix4(Matrix4 matrix, {AlignmentGeometry? origin}) {
    final values = matrix.storage;
    return Transform.matrix3d(
      values[0],
      values[1],
      values[2],
      values[3],
      values[4],
      values[5],
      values[6],
      values[7],
      values[8],
      values[9],
      values[10],
      values[11],
      values[12],
      values[13],
      values[14],
      values[15],
      origin: origin,
    );
  }

  /// 变换原点；未指定时由样式的 `transformOrigin` 或中心点决定。
  final AlignmentGeometry? origin;

  final (
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
    double,
  )
  _matrix;
  final _TransformFn _fn;
  final _TransformParameters _parameters;

  /// 创建带新变换原点的副本。
  Transform alignment(AlignmentGeometry value) => Transform._data(_matrix, value, _fn, _parameters);

  /// 转换为 Flutter 绘制矩阵。
  Matrix4 toMatrix4() {
    return Matrix4(
      _matrix.$1,
      _matrix.$2,
      _matrix.$3,
      _matrix.$4,
      _matrix.$5,
      _matrix.$6,
      _matrix.$7,
      _matrix.$8,
      _matrix.$9,
      _matrix.$10,
      _matrix.$11,
      _matrix.$12,
      _matrix.$13,
      _matrix.$14,
      _matrix.$15,
      _matrix.$16,
    );
  }

  /// 在两个变换间插值。
  static Transform? lerp(Transform? start, Transform? end, double t) {
    if (identical(start, end) || t <= 0.0) return start;
    if (t >= 1.0) return end;
    final effectiveStart = start ?? const Transform.identity();
    final effectiveEnd = end ?? const Transform.identity();
    final origin = t < 0.5 ? start?.origin : end?.origin;
    final byFn = _lerpByFn(effectiveStart, effectiveEnd, t, origin);
    if (byFn != null) return byFn;
    return Transform.matrix3d(
      lerpDouble(effectiveStart._matrix.$1, effectiveEnd._matrix.$1, t)!,
      lerpDouble(effectiveStart._matrix.$2, effectiveEnd._matrix.$2, t)!,
      lerpDouble(effectiveStart._matrix.$3, effectiveEnd._matrix.$3, t)!,
      lerpDouble(effectiveStart._matrix.$4, effectiveEnd._matrix.$4, t)!,
      lerpDouble(effectiveStart._matrix.$5, effectiveEnd._matrix.$5, t)!,
      lerpDouble(effectiveStart._matrix.$6, effectiveEnd._matrix.$6, t)!,
      lerpDouble(effectiveStart._matrix.$7, effectiveEnd._matrix.$7, t)!,
      lerpDouble(effectiveStart._matrix.$8, effectiveEnd._matrix.$8, t)!,
      lerpDouble(effectiveStart._matrix.$9, effectiveEnd._matrix.$9, t)!,
      lerpDouble(effectiveStart._matrix.$10, effectiveEnd._matrix.$10, t)!,
      lerpDouble(effectiveStart._matrix.$11, effectiveEnd._matrix.$11, t)!,
      lerpDouble(effectiveStart._matrix.$12, effectiveEnd._matrix.$12, t)!,
      lerpDouble(effectiveStart._matrix.$13, effectiveEnd._matrix.$13, t)!,
      lerpDouble(effectiveStart._matrix.$14, effectiveEnd._matrix.$14, t)!,
      lerpDouble(effectiveStart._matrix.$15, effectiveEnd._matrix.$15, t)!,
      lerpDouble(effectiveStart._matrix.$16, effectiveEnd._matrix.$16, t)!,
      origin: origin,
    );
  }

  /// rotate 轴向量比对容差（构造侧已归一化，仅吸收浮点噪声）。
  static const double _axisEpsilon = 1e-9;

  /// 同类来源函数按参数插值；不可按函数插值时返回 null，调用方回退矩阵插值。
  static Transform? _lerpByFn(Transform start, Transform end, double t, AlignmentGeometry? origin) {
    final sFn = start._fn;
    final eFn = end._fn;
    if (sFn == _TransformFn.matrix || eFn == _TransformFn.matrix) return null;
    Transform? result;
    if (sFn == _TransformFn.identity && eFn == _TransformFn.identity) {
      result = const Transform.identity();
    } else if (sFn == eFn || sFn == _TransformFn.identity || eFn == _TransformFn.identity) {
      final fn = sFn == _TransformFn.identity ? eFn : sFn;
      // identity 端以对侧函数的中性参数补位（CSS `none ↔ 函数` 同口径）。
      final from = sFn == _TransformFn.identity ? _neutralParamsOf(fn, end) : start._parameters;
      final to = eFn == _TransformFn.identity ? _neutralParamsOf(fn, start) : end._parameters;
      result = switch (fn) {
        _TransformFn.translate => Transform.translate3d(
          lerpDouble(from.$1, to.$1, t)!,
          lerpDouble(from.$2, to.$2, t)!,
          lerpDouble(from.$3, to.$3, t)!,
        ),
        _TransformFn.scale => Transform.scale3d(
          lerpDouble(from.$1, to.$1, t)!,
          lerpDouble(from.$2, to.$2, t)!,
          lerpDouble(from.$3, to.$3, t)!,
        ),
        _TransformFn.skew => Transform.skew(lerpDouble(from.$1, to.$1, t)!, lerpDouble(from.$2, to.$2, t)!),
        _TransformFn.rotate => _lerpRotate(from, to, t),
        // 不可达：identity 组合已在上方分支处理，matrix 已提前返回。
        _TransformFn.identity || _TransformFn.matrix => null,
      };
    }
    if (result == null) return null;
    return origin == null ? result : result.alignment(origin);
  }

  /// 来源函数的中性参数（CSS 中性元素）：translate 全 0、scale 全 1、skew
  /// 全 0、rotate 取对侧 [other] 的轴 + 零角。
  static _TransformParameters _neutralParamsOf(_TransformFn fn, Transform other) {
    return switch (fn) {
      _TransformFn.scale => (1.0, 1.0, 1.0, 0.0),
      _TransformFn.rotate => (other._parameters.$1, other._parameters.$2, other._parameters.$3, 0.0),
      _ => (0.0, 0.0, 0.0, 0.0),
    };
  }

  /// rotate 角度插值：零角端点轴任意（取对侧轴），否则轴一致才可插角度，
  /// 轴不同返回 null 回退矩阵插值。
  static Transform? _lerpRotate(_TransformParameters from, _TransformParameters to, double t) {
    final _TransformParameters axis;
    if (from.$4 == 0.0) {
      axis = to;
    } else if (to.$4 == 0.0 ||
        ((from.$1 - to.$1).abs() <= _axisEpsilon &&
            (from.$2 - to.$2).abs() <= _axisEpsilon &&
            (from.$3 - to.$3).abs() <= _axisEpsilon)) {
      axis = from;
    } else {
      return null;
    }
    return Transform.rotate3d(axis.$1, axis.$2, axis.$3, lerpDouble(from.$4, to.$4, t)!);
  }

  @override
  bool operator ==(Object other) => other is Transform && other._matrix == _matrix && other.origin == origin;

  @override
  int get hashCode => Object.hash(_matrix, origin);
}
