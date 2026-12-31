import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';

/// 有界区域内的等分网格。按行布局，不另外建立可滚动视口；末行不足时保留空位。
///
/// 适合小键盘、月份表格等需要随窗口伸缩的固定数量控件。
class const WinUniformGrid({
  super.key,
  required final int columns,
  required final List<Widget> children,
  final double spacing = 0,
}) extends StatelessWidget {
  this : assert(columns > 0), assert(spacing >= 0 && spacing < double.infinity);

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final rows = (children.length + columns - 1) ~/ columns;
    return LayoutBuilder(
      builder: (context, box) {
        assert(box.hasBoundedHeight && box.hasBoundedWidth, 'WinUniformGrid 需要有界的宽高。');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: math.min(spacing, box.maxHeight / rows),
          children: [
            for (int first = 0; first < children.length; first += columns)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: math.min(spacing, box.maxWidth / columns),
                  children: [
                    for (int i = first; i < first + columns; i++)
                      Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
