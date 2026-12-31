import 'dart:ui' as ui;

import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart';
import 'index.dart';

/// 按钮与可拖动滑钮共用的玻璃材质。按需加载，每个控件独立释放着色器。
mixin GlassSurface<T extends StatefulWidget> on State<T> {
  /// 当前外观是否使用默认胶囊的折射效果。
  bool get needsLens;

  /// 按控件尺寸选择背景的模糊和饱和度。着色器不可用时只应用此滤镜。
  Filter get glassBackdrop => fallback;
  Filter get glassFilter => _lens ?? glassBackdrop;
  static const fallback = Filter(blur: 6, saturate: 1.3);

  /// 光晕随触点展开，并向上缘偏移。深色背景降低照度，避免透镜中央变成白色光斑。
  static RadialGradient glow(Alignment light, {required bool dark, double lift = 1}) {
    final strength = lift.clamp(0.0, 1.0);
    return RadialGradient(
      center: Alignment(light.x, (light.y * .55 - .65).clamp(-1, 1)),
      radius: .68 + .64 * strength,
      colors: [.fromRGBO(255, 255, 255, (dark ? .16 : .35) * strength), const .new(0x00ffffff)],
    );
  }

  /// 斜入射光在左上和右下形成两段反光，侧面自然收窄，不画整圈边框。
  static const reflections = <BoxShadow>[
    .new(color: .new(0x220b1128), blurRadius: 12, offset: .new(0, 3)),
    .new(inset: true, color: .new(0x17082848), blurRadius: 4, offset: .new(0, -.8)),
    .new(inset: true, color: .new(0x40ffffff), blurRadius: 3, offset: .new(-.8, -1.4), spreadRadius: -.5),
    .new(inset: true, color: .new(0x9cffffff), offset: .new(.7, .95), spreadRadius: -.15),
    .new(inset: true, color: .new(0x72ffffff), offset: .new(-.6, -.8), spreadRadius: -.2),
  ];

  _GlassLens? _lens;
  bool _requestedLens = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareLens();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_requestedLens) _prepareLens();
  }

  /// 只为支持背景着色器的胶囊加载程序。加载期间沿用普通背景滤镜。
  Future<void> _prepareLens() async {
    if (_requestedLens || !ui.ImageFilter.isShaderFilterSupported || !needsLens) return;
    final preset = Components.instance;
    if (preset is! CupertinoComponents || !ControlSkin.forVersion(preset.version).canUseGlass(context)) return;
    _requestedLens = true;
    final program = await _GlassLens.program;
    if (!mounted || program == null) return;
    setState(() => _lens = _GlassLens(program.fragmentShader(), glassBackdrop));
  }

  @override
  void dispose() {
    _lens?.shader.dispose();
    super.dispose();
  }
}

/// 在已有的背景裁剪层上先柔化底图，再折射边缘。文字与图标不经过滤镜。
final class _GlassLens extends Filter {
  // 折射边缘需要足够清晰的底图，限制大面积背景的模糊强度。
  _GlassLens(this.shader, Filter backdrop) : super(blur: backdrop.blur?.clamp(0, 3.5), saturate: backdrop.saturate);

  /// 只共享程序，输入纹理和尺寸由引擎绑定。
  static final program = _load();
  final ui.FragmentShader shader;

  static Future<ui.FragmentProgram?> _load() async {
    try {
      return await ui.FragmentProgram.fromAsset('packages/ios_ui/shaders/button_lens.frag');
    } catch (error) {
      debugPrint('ios_ui 无法加载折射着色器，使用背景模糊：$error');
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
