import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components.dart';

/// 一套不可变的 Windows 外观值，不持有上下文、控件、焦点或调用方传入的样式。
@immutable
class ControlSkin {
  ControlSkin._(this.fluent, this.aero, this.dark, this.contrast, this.accent);

  // 三种外观 × 两种亮度 × 两种对比度。每个槽仅保留最近的强调色，拖动取色器不会累积旧色。
  static final _recent = List<ControlSkin?>.filled(12, null);

  /// 每个读者仍须登记局部依赖。只复用读完之后的值，不能缓存某个祖先的 BuildContext。
  factory ControlSkin.of(BuildContext context) {
    final fluent = WinFluent.of(context);
    final aero = !fluent && WinComponents.of(context).win7;
    final dark = ThemeModeProvider.isDark(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final accent = Div.maybeOf(context)?.primary ?? const Color(0xff0078d4);
    final mode = fluent
        ? 2
        : aero
        ? 1
        : 0;
    final slot = mode * 4 + (dark ? 2 : 0) + (contrast ? 1 : 0);
    final previous = _recent[slot];
    if (previous != null && previous.accent == accent) return previous;
    return _recent[slot] = ControlSkin._(fluent, aero, dark, contrast, accent);
  }

  final bool aero, fluent, contrast;
  final bool dark;
  final Color accent;

  /// 经典 Win10 对话框使用原生细描边；设置、Aero 和高对比度各自保留独立绘制。
  bool get classic => !fluent && !aero && !contrast;

  /// 经典对话框与现代设置页共用密度，控件在此基础上为大字号留出额外空间。
  double get controlHeight => fluent ? 32 : 24;
  double get controlFontSize => fluent
      ? 14
      : classic
      ? 12
      : 13;
  String? get controlFamily => classic ? 'Microsoft YaHei UI' : null;

  late final Color ink = contrast ? .new(dark ? 0xffffffff : 0xff000000) : .new(dark ? 0xfff5f5f5 : 0xff101010);
  late final Color muted = contrast ? .new(dark ? 0xffcccccc : 0xff444444) : .new(dark ? 0xff999999 : 0xff767676);
  late final Color edge = contrast
      ? ink
      : .new(
          dark
              ? 0xff777777
              : aero
              ? 0xff898989
              : 0xffadadad,
        );
  late final Color paper = .new(dark ? (contrast ? 0xff000000 : 0xff292929) : 0xffffffff);
  late final Color onAccent = foregroundFor(accent);

  /// 深灰在中亮度色上可能与白色一样发虚。只在两者都不够清晰时使用纯黑。
  Color foregroundFor(Color fill) {
    final luminance = Color.alphaBlend(fill, paper).computeLuminance();
    if (luminance <= 1.05 / 4.5 - .05) return const .new(0xffffffff);
    return luminance < .2 ? const .new(0xff000000) : const .new(0xff101010);
  }

  /// 品牌强调色可能过亮或过深。用于小字时向当前前景色靠近，而非改变整套个性化配色。
  late final Color link = _readableAccent(4.5);

  /// 细线与键盘焦点在极浅或极暗的强调色下也要能从面板上辨认出来。
  late final Color stroke = _readableAccent(3);

  /// 系统控件的蓝色热区略亮于应用强调色。自定义强调色仍跟随局部预设。
  bool get _systemBlue => !dark && accent == const Color(0xff0078d4);
  late final Color hotEdge = _systemBlue ? const .new(0xff0078d7) : stroke;
  late final Color onHot = foregroundFor(hotEdge);
  late final Color downEdge = _systemBlue ? const .new(0xff005499) : Color.lerp(stroke, ink, .28)!;
  late final Color hotFill = _systemBlue ? const .new(0xffe5f1fb) : Color.lerp(paper, stroke, .11)!;
  late final Color downFill = _systemBlue ? const .new(0xffcce4f7) : Color.lerp(paper, stroke, .20)!;

  /// Fluent 已选项的指针悬停底色。自定义强调色不强制使用系统蓝。
  late final Color selectedHover = _systemBlue ? const .new(0xff76b9ed) : Color.lerp(accent, paper, dark ? .3 : .46)!;
  late final Color controlInk = classic && !dark ? const .new(0xff000000) : ink;
  late final Color disabledInk = classic && !dark ? const .new(0xff6d6d6d) : muted;

  /// 仅用于外框，保证 125% 和 175% 缩放的单像素轮廓仍然锐利。
  static const nativeEdges = WinComponents.nativeEdges;

  /// 对齐连续色块的公共边，不挪动内部文字。其他预设保留各自的描边单位。
  StyleOptions? get lines => classic ? WinComponents.nativeLines : null;

  /// 需要为边线实际预留布局空间时才换算，不能再把此值传给使用物理单位的 border。
  double lineExtent(BuildContext context) => classic ? 1 / (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1) : 1;

  /// 地址路径与可编辑文本共用前缀槽，不能在两种状态下分别居中估算文字起点。
  static const prefixPadding = EdgeInsetsDirectional.only(start: 6, end: 1);

  /// 不可编辑的组合框与对话框按钮同属 Win32 按钮表面。两者的焦点和禁用文字另行处理。
  late final Style pushSurface = .new(
    options: nativeEdges,
    bgColor: .new(dark ? 0xff333333 : 0xffe1e1e1),
    border: .all(borderColor: edge),
    color: controlInk,
    iconColor: controlInk,
    onHover: .new(
      bgColor: hotFill,
      border: .all(borderColor: hotEdge),
    ),
    onTap: pushed,
    onDisabled: .new(
      bgColor: .new(dark ? 0xff2b2b2b : 0xffcccccc),
      border: .all(borderColor: .new(dark ? 0xff555555 : 0xffbfbfbf)),
      color: disabledInk,
      iconColor: disabledInk,
    ),
  );
  late final Style pushed = .new(
    bgColor: downFill,
    border: .all(borderColor: downEdge),
  );

  /// 编辑类控件的边框只在聚焦时变蓝；仅悬停时是深色而不是强调色。
  late final Color editEdge = contrast ? ink : .new(dark ? 0xff858585 : 0xff7a7a7a);
  late final Color editHover = contrast ? ink : .new(dark ? 0xffd8d8d8 : 0xff171717);
  late final Color editDisabled = contrast ? muted : .new(dark ? 0xff5a5a5a : 0xffcccccc);
  late final Color readOnlyFill = contrast ? paper : .new(dark ? 0xff353535 : 0xfff0f0f0);

  Color _readableAccent(double minimum) {
    final background = paper.computeLuminance() + .05;
    for (final amount in const [0.0, .12, .25, .4, .6]) {
      final value = amount == 0 ? accent : Color.lerp(accent, ink, amount)!;
      final foreground = Color.alphaBlend(value, paper).computeLuminance() + .05;
      if (foreground >= minimum * background || background >= minimum * foreground) return value;
    }
    return ink;
  }

  /// Aero 内缘高光和反向阴影。内凹用于文本框与按下状态。
  List<BoxShadow> relief({bool pressed = false}) => pressed ? _inset : _raised;

  late final _inset = _bevel(true);
  late final _raised = _bevel(false);

  List<BoxShadow> _bevel(bool pressed) {
    final highlight = Color(dark ? 0x35ffffff : 0xbfffffff);
    final shade = Color(dark ? 0x70000000 : 0x3b000000);
    return .unmodifiable(<BoxShadow>[
      .new(color: pressed ? shade : highlight, offset: const .new(1, 1), inset: true),
      .new(color: pressed ? highlight : shade, offset: const .new(-1, -1), inset: true),
    ]);
  }

  late final Style focus = .new(
    outline: .new(
      outlineColor: aero ? ink : stroke,
      outlineStyle: aero ? .dotted : .solid,
      outlineWidth: contrast ? 2 : 1,
      outlineOffset: 1,
    ),
  );

  /// 贴边排列的命令和列表项不能将焦点框画到相邻控件上。
  late final Style innerFocus = .new(outline: focus.outline?.copyWith(outlineOffset: -2));

  static const transition = <Transition>[
    .fields({.bgColor, .border}, .new(milliseconds: 80)),
  ];
}
