import 'package:core_widgets/cores.dart' show StyleContext;
import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart' show CupertinoComponents, CupertinoVersion;

part 'ios18.dart';
part 'ios26.dart';

/// 只存放共享尺寸、单一控件的微小外观差异与版本选择，不持有上下文或交互状态。
/// 布局或材质不同的控件由各自目录的分版本文件负责绘制。
@immutable
final class ControlSkin {
  const ControlSkin._({
    required this.liquid,
    required this.navigationHeight,
    required this.sidebarRadius,
    required this.formRowHeight,
    required this.checkboxRadius,
    required this.calendarRadius,
    required this.spectrumRadius,
    required this.pickerRadius,
    required this.fieldRadius,
    required this.trackThickness,
    required this.emptyIconSize,
    required this.emptyTitleSize,
    required this.dialogWidth,
    required this.dialogScale,
    required this.panelRadius,
    required this.selectionRadius,
  });

  /// 读取应用选定的设计版本。对比度、亮度等继续随组件树更新。
  static ControlSkin of(BuildContext context) {
    final preset = CupertinoComponents.of(context);
    return forVersion(StyleContext(context).getVar<CupertinoVersion>(CupertinoVersion) ?? preset.version);
  }

  /// 不依赖组件树的版本选择，供可选的着色器预加载等场景使用。
  static ControlSkin forVersion(CupertinoVersion version) => switch (version) {
    .ios18 => _ios18,
    .ios26 => _ios26,
  };

  /// 高对比度下保留控件形状，但不采样背景。
  bool canUseGlass(BuildContext context) => liquid && !MediaQuery.highContrastOf(context);

  /// 是否使用液态玻璃的形状与交互。高对比度只替换材质，不改变布局。
  final bool liquid;

  /// 固定导航栏与折叠大标题共用的高度，不含顶部安全区。
  final double navigationHeight;
  final double sidebarRadius;
  final double formRowHeight;
  final double checkboxRadius;
  final double calendarRadius;
  final double spectrumRadius;
  final double pickerRadius;
  final double fieldRadius;

  /// 进度条与可拖动滑轨共用的默认粗细。
  final double trackThickness;
  final double emptyIconSize;
  final double emptyTitleSize;

  /// 对话框路由与内建确认弹窗共用的默认宽度。
  final double dialogWidth;

  /// 对话框入场时相对最终尺寸的起始比例。
  final double dialogScale;
  final double panelRadius;
  final double selectionRadius;
}
