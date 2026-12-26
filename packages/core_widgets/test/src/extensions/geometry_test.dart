import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('坐标与尺寸互转保留分量，位移方向只考虑指定轴', () {
    final delta = Offset(-3.5, 8);
    expect(delta.toSize, Size(-3.5, 8));
    expect(delta.toSize.toOffset, delta);
    expect(delta.directionOf(.horizontal), AxisDirection.left);
    expect(delta.directionOf(.vertical), AxisDirection.down);
    expect((-delta).directionOf(.horizontal), AxisDirection.right);
    expect((-delta).directionOf(.vertical), AxisDirection.up);
    expect(Offset.zero.directionOf(.horizontal), AxisDirection.right);
    expect(Offset.zero.directionOf(.vertical), AxisDirection.down);
  });

  test('坐标限制支持偏移、零尺寸和闭合边界', () {
    final rect = Rect.fromLTRB(-10, 5, 20, 25);
    expect(Offset(-20, 40).clampToRect(rect), rect.bottomLeft);
    expect(Offset(30, -2).clampToRect(rect), rect.topRight);
    expect(rect.center.clampToRect(rect), rect.center);
    expect(rect.center.clampToRect(Rect.zero), Offset.zero);
    expect(Offset(-1, 30).clampToSize(Size(10, 20)), Offset(0, 20));
  });
}
