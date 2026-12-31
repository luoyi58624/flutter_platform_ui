import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widget_previews.dart' show Preview;

/// Shapes and motion.
@Preview(name: 'Shapes and motion', group: 'Div', size: .new(640, 144))
Widget divBasic() => Center(
  child: FittedBox(fit: .scaleDown, child: rectangles),
);

final rectangles = Row(
  mainAxisSize: .min,
  spacing: 16,
  children: [
    // Fill
    const Div(style: .new(width: 120, height: 80, bgColor: .new(0xFF409EFF))),
    // Round the corners
    Div(
      style: .new(
        width: 120,
        height: 80,
        bgColor: .new(0xFF409EFF),
        borderRadius: .circular(16),
      ),
    ),
    // Animate both fill and corners on hover or press.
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

final active = Style(bgColor: .new(0xFF805AD5), borderRadius: .circular(40));
