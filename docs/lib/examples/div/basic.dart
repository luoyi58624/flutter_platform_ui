import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style, Transition;

const rectangles = Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 16,
  children: [
    // 纯色矩形
    Div(
      style: Style(
        width: 120,
        height: 80,
        bgColor: Color(0xFF409EFF),
      ),
    ),
    // 加上圆角
    Div(
      style: Style(
        width: 120,
        height: 80,
        bgColor: Color(0xFF409EFF),
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
    // 悬停或按住时，颜色和圆角一起变化
    Div(
      style: Style(
        width: 120,
        height: 80,
        bgColor: Color(0xFF409EFF),
        borderRadius: BorderRadius.all(Radius.circular(16)),
        onHover: active,
        onTap: active,
        transition: [Transition.all(Duration(milliseconds: 300))],
      ),
    ),
  ],
);

const active = Style(
  bgColor: Color(0xFF805AD5),
  borderRadius: BorderRadius.all(Radius.circular(40)),
);
