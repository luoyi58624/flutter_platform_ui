import 'package:core_widgets/cores.dart' show SelectionAutoScrollConfig;
import 'package:core_widgets/flutter_widgets.dart' show Axis;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart' show SelectionAutoScrollMath;

void main() {
  test('边缘深度保持感应带边界、末端矩形和坐标平移合同', () {
    final expected = <double, double>{80: -40, 100: -20, 119: -1, 120: 0, 200: 0, 280: 0, 281: 2, 300: 21, 380: 101};
    for (final entry in expected.entries) {
      expect(SelectionAutoScrollMath.edgeDepth(entry.key, 100, 300, 20), entry.value);
      expect(SelectionAutoScrollMath.edgeDepth(entry.key - 100, 0, 200, 20), entry.value);
    }
    expect(SelectionAutoScrollMath.edgeDepth(100, 100, 100, 20), 0);
    expect(SelectionAutoScrollMath.edgeDepth(300, 100, 300, 0), 0);
    expect(SelectionAutoScrollMath.edgeDepth(400, 100, 300, 0), 100);
    expect(SelectionAutoScrollMath.edgeDepth(99, 100, 300, 0), -1);
    expect(SelectionAutoScrollMath.edgeDepth(105, 100, 110, 100), 0);
  });

  test('横纵感应带独立覆盖，保留未指定的轴和速度曲线', () {
    const touch = SelectionAutoScrollConfig.touch;
    expect(touch.beltExtentFor(Axis.vertical), 100);
    expect(touch.beltExtentFor(Axis.horizontal), 40);
    final documentMouse = SelectionAutoScrollConfig.documentMouse;
    expect(documentMouse.beltExtentFor(Axis.vertical), 20);
    expect(documentMouse.beltExtentFor(Axis.horizontal), 40);
    const mouse = SelectionAutoScrollConfig.mouse;
    expect(mouse.beltExtentFor(Axis.vertical), 20);
    expect(mouse.beltExtentFor(Axis.horizontal), 20);

    final vertical = touch.withBeltExtents(vertical: 12);
    expect(vertical.beltExtentFor(Axis.vertical), 12);
    expect(vertical.beltExtentFor(Axis.horizontal), 40);
    final horizontal = touch.withBeltExtents(horizontal: 0);
    expect(horizontal.beltExtentFor(Axis.vertical), 100);
    expect(horizontal.beltExtentFor(Axis.horizontal), 0);
    expect(SelectionAutoScrollMath.frameDelta(75, horizontal), SelectionAutoScrollMath.frameDelta(75, touch));

    const equalAxes = SelectionAutoScrollConfig(beltExtent: 30, speedRampExtent: 100, maxFrameDelta: 60);
    expect(equalAxes.withBeltExtents(vertical: 12).beltExtentFor(Axis.horizontal), 30);
  });

  test('桌面与触摸共享加速曲线，方向、起步、封顶与宿主容差保持独立', () {
    final mouse = SelectionAutoScrollConfig.mouse;
    expect(SelectionAutoScrollMath.frameDelta(0, mouse), 0);
    expect(SelectionAutoScrollMath.frameDelta(10, mouse), closeTo(14.95, 1e-9));
    expect(SelectionAutoScrollMath.frameDelta(-10, mouse), closeTo(-14.95, 1e-9));
    expect(SelectionAutoScrollMath.frameDelta(1000, mouse), 1000);
    expect(SelectionAutoScrollMath.frameDelta(.1, mouse, epsilon: .1), 0);
    expect(SelectionAutoScrollMath.frameDelta(.1, mouse), greaterThan(5));
    expect(SelectionAutoScrollMath.frameDelta(75, SelectionAutoScrollConfig.touch), 36);
    expect(SelectionAutoScrollMath.frameDelta(-150, SelectionAutoScrollConfig.touch), -132);
  });
}
