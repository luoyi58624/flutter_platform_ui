part of 'button.dart';

/// 复用基础按钮已有的背景裁剪层，先柔化底图，再折射边缘。文字与图标不经过滤镜。
final class _ButtonLens extends Filter {
  _ButtonLens(this.shader) : super(blur: 3.5, saturate: 1.3);

  /// 只共享程序。每个按钮保有独立的着色器，输入纹理和尺寸由引擎绑定。
  static final program = _load();
  final ui.FragmentShader shader;

  static Future<ui.FragmentProgram?> _load() async {
    try {
      return await ui.FragmentProgram.fromAsset('packages/ios_ui/shaders/button_lens.frag');
    } catch (error) {
      debugPrint('CupertinoButton 无法加载折射着色器，使用背景模糊：$error');
      return null;
    }
  }

  late final ui.ImageFilter _filter = .compose(
    inner: super.resolveToImageFilter()!,
    outer: .shader(shader, filterQuality: .low),
  );

  @override
  ui.ImageFilter resolveToImageFilter() => _filter;
}
