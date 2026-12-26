part of 'style.dart';

/// 滤镜聚合值对象 —— CSS `filter` / `backdrop-filter` 的 Div 对应。
@immutable
class Filter {
  /// 创建。全字段可选，只声明需要的分量。
  const Filter({
    this.blur,
    this.blurX,
    this.blurY,
    this.saturate,
    this.brightness,
    this.contrast,
    this.grayscale,
    this.sepia,
    this.invert,
    this.hueRotate,
    this.opacity,
  }) : assert(
         blur == null || (blurX == null && blurY == null),
         'blur 与 blurX/blurY 互斥：blur 是各向同性短手，声明 blur 时不能再声明 blurX/blurY。',
       );

  /// 恒等滤镜 —— 视觉上完全等价"未声明 filter"。
  ///
  /// **作用**：[lerp] 在单侧 null 时把 null 替换成 [identity]，让所有分量
  /// 从恒等值平滑过渡到目标值（模糊渐入、饱和度渐变），避免硬切。
  static const Filter identity = Filter();

  /// 高斯模糊 —— CSS `blur(x)`，数值即 stdDeviation（sigma），**与 CSS
  /// 像素值一一对应，零换算**。`num`。
  final double? blur;

  /// 水平方向模糊 sigma（各向异性进阶用法）。`num`。
  final double? blurX;

  /// 垂直方向模糊 sigma。`num`。
  final double? blurY;

  /// 饱和度 —— CSS `saturate(x)`。1 = 不变，0 = 完全去饱和，>1 过饱和。
  /// `num`。
  final double? saturate;

  /// 亮度 —— CSS `brightness(x)`。1 = 不变，0 = 全黑，>1 提亮。
  /// `num`。
  final double? brightness;

  /// 对比度 —— CSS `contrast(x)`。1 = 不变，0 = 全灰。`num`。
  final double? contrast;

  /// 灰度 —— CSS `grayscale(x)`。0 = 不变，1 = 完全灰度。`num`。
  final double? grayscale;

  /// 褐色 —— CSS `sepia(x)`。0 = 不变，1 = 完全褐色。`num`。
  final double? sepia;

  /// 反相 —— CSS `invert(x)`。0 = 不变，1 = 完全反相。`num`。
  final double? invert;

  /// 色相旋转 —— CSS `hue-rotate(xdeg)`，单位**度**。0 = 不变。
  /// `num`。
  final double? hueRotate;

  /// 滤镜内透明度 —— CSS `opacity(x)` 滤镜函数。1 = 不变。`num`。
  final double? opacity;

  /// 是否所有分量都未声明（恒等滤镜，消费点可跳过 layer）。
  bool get isIdentity =>
      blur == null &&
      blurX == null &&
      blurY == null &&
      saturate == null &&
      brightness == null &&
      contrast == null &&
      grayscale == null &&
      sepia == null &&
      invert == null &&
      hueRotate == null &&
      opacity == null;

  /// 副本工厂（手写 copyWith，不依赖 generator）。
  Filter copyWith({
    double? blur,
    double? blurX,
    double? blurY,
    double? saturate,
    double? brightness,
    double? contrast,
    double? grayscale,
    double? sepia,
    double? invert,
    double? hueRotate,
    double? opacity,
  }) {
    return Filter(
      blur: blur ?? this.blur,
      blurX: blurX ?? this.blurX,
      blurY: blurY ?? this.blurY,
      saturate: saturate ?? this.saturate,
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      grayscale: grayscale ?? this.grayscale,
      sepia: sepia ?? this.sepia,
      invert: invert ?? this.invert,
      hueRotate: hueRotate ?? this.hueRotate,
      opacity: opacity ?? this.opacity,
    );
  }

  static double? _lerpSlot(double? a, double? b, double t, double fallback) =>
      a == null && b == null ? null : lerpDouble(a ?? fallback, b ?? fallback, t);

  /// 平滑插值。
  ///
  /// **空值语义**：单侧 null 用 [identity] 替换 —— 每个分量从各自的 CSS
  /// 恒等默认值（blur 0 / saturate 1 / grayscale 0…）渐入 / 渐出，视觉连续。
  /// 完成态由 driver 写回原 to（含 null），committed 层不残留 identity。
  static Filter? lerp(Filter? a, Filter? b, double t) {
    if (identical(a, b)) return a;
    if (a == null && b == null) return null;
    final from = a ?? identity;
    final to = b ?? identity;
    return Filter(
      blur: _lerpSlot(from.blur, to.blur, t, 0),
      blurX: _lerpSlot(from.blurX, to.blurX, t, 0),
      blurY: _lerpSlot(from.blurY, to.blurY, t, 0),
      saturate: _lerpSlot(from.saturate, to.saturate, t, 1),
      brightness: _lerpSlot(from.brightness, to.brightness, t, 1),
      contrast: _lerpSlot(from.contrast, to.contrast, t, 1),
      grayscale: _lerpSlot(from.grayscale, to.grayscale, t, 0),
      sepia: _lerpSlot(from.sepia, to.sepia, t, 0),
      invert: _lerpSlot(from.invert, to.invert, t, 0),
      hueRotate: _lerpSlot(from.hueRotate, to.hueRotate, t, 0),
      opacity: _lerpSlot(from.opacity, to.opacity, t, 1),
    );
  }

  /// 消费点解析：折算成 `dart:ui` [ImageFilter]（blur 与颜色矩阵按需
  /// compose），恒等滤镜返回 null（跳过 layer，零开销）。
  ImageFilter? resolveToImageFilter() {
    final sx = blur ?? blurX ?? 0;
    final sy = blur ?? blurY ?? 0;
    final ImageFilter? blurFilter = (sx > 0 || sy > 0) ? ImageFilter.blur(sigmaX: sx, sigmaY: sy) : null;

    final matrix = _composeColorMatrix();
    final ImageFilter? colorFilter = matrix == null ? null : ColorFilter.matrix(matrix);

    if (blurFilter == null) return colorFilter;
    if (colorFilter == null) return blurFilter;
    // 先做颜色变换、再模糊（CSS filter 链从左到右 = compose inner→outer；
    // 顺序固定，用户不接触 compose）。
    return ImageFilter.compose(outer: blurFilter, inner: colorFilter);
  }

  /// 按 CSS Filter Effects 规范矩阵合成颜色滤镜（全恒等 → null）。
  ///
  /// 各函数的 4×5 矩阵定义见 <https://www.w3.org/TR/filter-effects-1/>；
  /// 多分量同时声明时按固定顺序左乘合成为单个矩阵（一次 ColorFilter，
  /// 不叠 layer）。
  List<double>? _composeColorMatrix() {
    final saturate = this.saturate ?? 1.0;
    final brightness = this.brightness ?? 1.0;
    final contrast = this.contrast ?? 1.0;
    final grayscale = this.grayscale ?? 0.0;
    final sepia = this.sepia ?? 0.0;
    final invert = this.invert ?? 0.0;
    final hueRotate = this.hueRotate ?? 0.0;
    final opacity = this.opacity ?? 1.0;
    List<double>? m;
    void mul(List<double> next) => m = m == null ? next : _multiplyColorMatrix(next, m!);
    // RGB 等比缩放/偏移和独立 alpha 缩放共用仿射矩阵，合成顺序保持不变。
    void affine(double rgb, double offset, {double alpha = 1}) => mul(<double>[
      rgb, 0, 0, 0, offset, //
      0, rgb, 0, 0, offset,
      0, 0, rgb, 0, offset,
      0, 0, 0, alpha, 0,
    ]);

    if (grayscale != 0) {
      final g = 1 - grayscale.clamp(0.0, 1.0);
      mul(<double>[
        0.2126 + 0.7874 * g, 0.7152 - 0.7152 * g, 0.0722 - 0.0722 * g, 0, 0, //
        0.2126 - 0.2126 * g, 0.7152 + 0.2848 * g, 0.0722 - 0.0722 * g, 0, 0,
        0.2126 - 0.2126 * g, 0.7152 - 0.7152 * g, 0.0722 + 0.9278 * g, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    }
    if (sepia != 0) {
      final s = 1 - sepia.clamp(0.0, 1.0);
      mul(<double>[
        0.393 + 0.607 * s, 0.769 - 0.769 * s, 0.189 - 0.189 * s, 0, 0, //
        0.349 - 0.349 * s, 0.686 + 0.314 * s, 0.168 - 0.168 * s, 0, 0,
        0.272 - 0.272 * s, 0.534 - 0.534 * s, 0.131 + 0.869 * s, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    }
    if (saturate != 1) {
      final s = saturate;
      mul(<double>[
        0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, 0, //
        0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, 0,
        0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    }
    if (hueRotate != 0) {
      final rad = hueRotate * math.pi / 180;
      final c = math.cos(rad);
      final s = math.sin(rad);
      mul(<double>[
        0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0, //
        0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0,
        0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    }
    if (invert != 0) {
      final i = invert.clamp(0.0, 1.0);
      affine(1 - 2 * i, i * 255);
    }
    if (brightness != 1) affine(brightness < 0 ? 0 : brightness, 0);
    if (contrast != 1) {
      final c = contrast < 0 ? 0.0 : contrast;
      affine(c, (1 - c) / 2 * 255);
    }
    if (opacity != 1) affine(1, 0, alpha: opacity.clamp(0.0, 1.0));
    return m;
  }

  /// 4×5 颜色矩阵乘法：`a × b`（先应用 b、再应用 a）。
  static List<double> _multiplyColorMatrix(List<double> a, List<double> b) {
    final out = List<double>.filled(20, 0);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 5; col++) {
        var v = 0.0;
        for (var k = 0; k < 4; k++) {
          v += a[row * 5 + k] * b[k * 5 + col];
        }
        if (col == 4) v += a[row * 5 + 4];
        out[row * 5 + col] = v;
      }
    }
    return out;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Filter &&
        blur == other.blur &&
        blurX == other.blurX &&
        blurY == other.blurY &&
        saturate == other.saturate &&
        brightness == other.brightness &&
        contrast == other.contrast &&
        grayscale == other.grayscale &&
        sepia == other.sepia &&
        invert == other.invert &&
        hueRotate == other.hueRotate &&
        opacity == other.opacity;
  }

  @override
  int get hashCode =>
      Object.hash(blur, blurX, blurY, saturate, brightness, contrast, grayscale, sepia, invert, hueRotate, opacity);

  @override
  String toString() {
    final parts = <String>[
      if (blur != null) 'blur: $blur',
      if (blurX != null) 'blurX: $blurX',
      if (blurY != null) 'blurY: $blurY',
      if (saturate != null) 'saturate: $saturate',
      if (brightness != null) 'brightness: $brightness',
      if (contrast != null) 'contrast: $contrast',
      if (grayscale != null) 'grayscale: $grayscale',
      if (sepia != null) 'sepia: $sepia',
      if (invert != null) 'invert: $invert',
      if (hueRotate != null) 'hueRotate: $hueRotate',
      if (opacity != null) 'opacity: $opacity',
    ];
    return 'Filter(${parts.join(', ')})';
  }
}
