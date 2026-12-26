import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('四个物理方向分别指向对应边的中点，翻转保持所在轴', () {
    for (final (direction, axis, opposite, alignment) in <(AxisDirection, Axis, AxisDirection, Alignment)>[
      (.up, .vertical, .down, .topCenter),
      (.down, .vertical, .up, .bottomCenter),
      (.left, .horizontal, .right, .centerLeft),
      (.right, .horizontal, .left, .centerRight),
    ]) {
      expect(axis.isHorizontal, axis == Axis.horizontal);
      expect(axis.isVertical, axis == Axis.vertical);
      expect(direction.isHorizontal, axis.isHorizontal);
      expect(direction.isVertical, axis.isVertical);
      expect(direction.flipped, opposite);
      expect(direction.toAlignment, alignment);
    }
  });
}
