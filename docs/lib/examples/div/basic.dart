import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

final rectangles = Row(
  mainAxisSize: .min,
  spacing: 16,
  children: [
    // 纯色矩形
    const Div(
      style: .new(
        width: 120,
        height: 80,
        bgColor: .new(0xFF409EFF),
      ),
    ),
    // 加上圆角
    Div(
      style: .new(
        width: 120,
        height: 80,
        bgColor: .new(0xFF409EFF),
        borderRadius: .circular(16),
      ),
    ),
    // 悬停或按住时，颜色和圆角一起变化
    Div(
      style: .new(
        width: 120,
        height: 80,
        bgColor: .new(0xFF409EFF),
        borderRadius: .circular(16),
        onHover: active,
        onTap: active,
        transition: [.all()],
      ),
    ),
  ],
);

final active = Style(
  bgColor: .new(0xFF805AD5),
  borderRadius: .circular(40),
);
