import 'package:core_widgets/base_widgets.dart'
    show
        AppBarThemeData,
        ButtonThemeData,
        Form,
        FormItem,
        GroupBoxThemeData,
        PickerThemeData,
        SliderThemeData,
        SwitchThemeData;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import '../commons/color.dart';
import '../commons/shadow.dart';
import '../components/basic/icon/index.dart';
import '../components/form/slider/index.dart' show AndroidSliderStyle;
import '../selection/menus.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 组件使用的 Material 设计版本，与设备系统版本无关。
enum AndroidVersion {
  /// 当前默认外观。
  m2,

  /// 预留 Material 3；独立外观实现之前沿用 M2。
  m3,
}

/// 安装品牌配色、图标和选区工具栏。滚动条与刷新器继续按当前平台选择。
class AndroidComponents extends Components {
  const AndroidComponents({this.version = .m2});

  /// 整个应用共用的设计版本，切换时无需替换组件。
  final AndroidVersion version;

  /// WidgetsApp 需要本地化日期、时间等控件时传给 localizationsDelegates。
  /// 这里包含 material_ui 自己的本地化类型，与 Flutter Material 的同名类型不同。
  static const localizationsDelegates = GlobalMaterialLocalizations.delegates;

  @override
  Style get style => switch (version) {
    .m2 => _m2Style,
    .m3 => _m3Style,
  };

  @override
  PlatformIcons get icons => const AndroidPlatformIcons();

  @override
  SelectionStyle get selectionStyle => const AndroidSelectionStyle();
}

/// 为选区工具栏补充系统操作，并在表单报错时给提示首行留出空间。
class AndroidSelectionStyle extends SelectionStyle {
  const AndroidSelectionStyle();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => AndroidSelectionMenus.toolbar;

  @override
  SelectionHandleBuilder? get handleBuilder => _buildHandle;

  /// 水滴以尖端对齐光标。只缩放绘制，不改尺寸、锚点或 44px 热区，
  /// 否则热区会向上移动，拦截用户点击光标旁边的文字。
  SelectionHandleSpec? _buildHandle(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) {
    final handle = super.handleBuilder?.call(context, direction: direction, color: color, stemLength: stemLength);
    // 原生 iOS 选区杆的锚点不在顶部，保留其长度与圆点位置。
    if (handle == null || handle.anchor.dy != 0) return handle;
    final item = FormItem.maybeOf(context);
    if (item == null || !item.growForError) return handle;
    final prop = item.prop;
    final error =
        item.error ?? (prop == null ? null : Form.maybeOf(context, listen: true, prop: prop)?.errorMessages[prop]);
    var scale = 1.0;
    if (error?.isNotEmpty == true) {
      // 常规与紧凑错误槽顶部各有 4 / 2px 间距，水滴相应限制为 14 / 12px。
      final gap = item.errorStyle?.padding?.resolve(Directionality.of(context)).top ?? 0;
      final limit = 10.0 + gap.clamp(0.0, 4.0);
      if (handle.size.height > limit) scale = limit / handle.size.height;
    }
    return (
      size: handle.size,
      anchor: handle.anchor,
      child: IgnorePointer(
        child: Div(
          // 外层选区宿主按原锚点处理命中，缩放只施加在手柄图形上。
          style: .new(
            transform: .scale(scale),
            transformOrigin: Alignment(handle.anchor.dx * 2 / handle.size.width - 1, -1),
          ),
          child: handle.child,
        ),
      ),
    );
  }
}
