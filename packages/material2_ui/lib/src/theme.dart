import 'package:material2_ui/src/core.dart';

import 'commons/color.dart';

/// 将原 Material 2 的明暗配色作为样式变量提供，不注册或分发组件。
abstract final class M2Theme {
  /// 直接使用单个组件时补上默认配色；已有 Div 时沿用祖先提供的变量。
  static Widget withDefaults(BuildContext context, WidgetBuilder builder) {
    if (Div.maybeOf(context) != null) return builder(context);
    return Div(
      style: style,
      child: Builder(builder: builder),
    );
  }

  /// 交给 [ComponentProvider.style] 设置应用配色，或用 [Div] 只包裹某个区域。
  static final style = Style(
    vars: {
      Tokens.textColor: Color(0xff242424),
      // 无投影的平面卡片也要能与页面底色区分。
      Tokens.bgColor: Color(0xfff5f5f5),
      Tokens.cardColor: Color(0xffffffff),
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
        ThemeType.primary: M2Colors.purple,
        ThemeType.secondary: Color(0xff887eb5),
        ThemeType.success: Color(0xff589477),
        ThemeType.info: Color(0xff6489af),
        ThemeType.warning: Color(0xffb58b51),
        ThemeType.error: Color(0xffb96874),
      },
    ),
  );
}
