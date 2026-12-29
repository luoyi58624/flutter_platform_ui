import 'package:core_widgets/base_widgets.dart' show ButtonThemeData, Form, FormItem;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import '../commons/color.dart';
import '../components/basic/icon.dart';
import '../selection/menus.dart';

/// 安装品牌配色、图标和选区工具栏。滚动条与刷新器继续按当前平台选择。
class M2Components extends Components {
  const M2Components();

  /// WidgetsApp 需要本地化日期、时间等控件时传给 localizationsDelegates。
  /// 这里包含 material_ui 自己的本地化类型，与 Flutter Material 的同名类型不同。
  static const localizationsDelegates = GlobalMaterialLocalizations.delegates;

  @override
  Style get style => _style;

  static final _style = const Components().style.merge(
    Style(
      vars: {
        Tokens.textColor: Color(0xff242424),
        // 无投影的平面卡片也要能与页面底色区分。
        Tokens.bgColor: Color(0xfff5f5f5),
        Tokens.cardColor: Color(0xffffffff),
        Tokens.button: const ButtonThemeData(
          height: 36,
          blockHeight: 44,
          rounded: 6,
          fontSize: 14,
          bgColor: .new(0xffeeeeee),
          borderWidth: 1,
        ),
        ThemeType.primary: Color(0xff6200ee),
        ThemeType.secondary: Color(0xff6200ee),
        ThemeType.success: M2Colors.green,
        ThemeType.info: M2Colors.grey,
        ThemeType.warning: M2Colors.orange,
        ThemeType.error: Color(0xffb00020),
      },
      onDark: Style(
        vars: {
          Tokens.textColor: Color(0xfff5f5f5),
          Tokens.bgColor: Color(0xff181818),
          Tokens.cardColor: Color(0xff252525),
          Tokens.button: const ButtonThemeData(bgColor: .new(0xff414141)),
          ThemeType.primary: M2Colors.purple,
          ThemeType.secondary: Color(0xff887eb5),
          ThemeType.success: Color(0xff589477),
          ThemeType.info: Color(0xff6489af),
          ThemeType.warning: Color(0xffb58b51),
          ThemeType.error: Color(0xffb96874),
        },
      ),
    ),
  );

  @override
  PlatformIcons get icons => const M2PlatformIcons();

  @override
  SelectionStyle get selectionStyle => const M2SelectionStyle();
}

/// 为选区工具栏补充系统操作，并在表单报错时给提示首行留出空间。
class M2SelectionStyle extends SelectionStyle {
  const M2SelectionStyle();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => MaterialSelectionMenus.toolbar;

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

/// Material 2 的滚动条入口，直接复用核心 [Scrollbar] 的主题配色和交互。
typedef M2Scrollbar = Scrollbar;
