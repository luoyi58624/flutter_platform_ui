import '../../../components/token.dart' show TokenExt;
import '../../../official_widgets.dart';
import '../../div/index.dart' show BoxShadow, Div, Filter, Style;

/// 菜单和浮动工具条共用的分割线，仅分割线订阅所在面板的颜色变量。
class const MenuDivider(final Style style, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (style.bgColor != null) return Div(style: style);
    return Div(style: style.copyWith(bgColor: Div.of(context).dividerColor));
  }
}

/// 仅在包内共享。横向工具条与纵向菜单使用相同的字形、背景和触摸反馈。
abstract final class MobileActionStyle {
  static const rowHeight = 42.0;
  static const edge = 4.0;
  static const minWidth = 156.0;
  static const maxWidth = 210.0;
  static const disabledOpacity = .36;
  static const ink = Color(0xff222222);
  static const darkInk = Color(0xffe8eaed);
  static const fontSize = 14.0;
  static const weight = FontWeight.w500;
  static const pressed = Style(
    bgColor: Color.fromRGBO(34, 34, 34, .1),
    onDark: Style(bgColor: Color.fromRGBO(232, 234, 237, .14)),
  );

  static const panel = Style(
    minWidth: minWidth,
    maxWidth: maxWidth,
    padding: EdgeInsets.symmetric(vertical: edge),
    userSelect: .none,
    color: ink,
    iconColor: ink,
    iconSize: 20,
    fontSize: fontSize,
    fontWeight: weight,
    bgColor: Color(0xeafdfdfd),
    onDark: Style(bgColor: Color(0xe82c2c2c), color: darkInk, iconColor: darkInk),
    clipBehavior: .antiAlias,
    borderRadius: BorderRadius.all(Radius.circular(10)),
    backdropFilter: Filter(blur: 13),
    boxShadow: [BoxShadow(color: Color(0x33000000), offset: Offset(0, 6), blurRadius: 20, spreadRadius: -2)],
  );

  /// 横向工具条按按钮总宽排版，不受纵向菜单宽度范围和首尾留白限制。
  static final toolbar = panel.copyWith(minWidth: null, maxWidth: null, padding: null);
}
