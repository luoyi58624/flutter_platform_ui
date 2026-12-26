import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_scene.dart';

void main() {
  const platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.windows,
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  for (final direction in TextDirection.values) {
    testWidgets('根菜单两轴独立翻转、四角避让和行内阅读顺序：${direction.name}', (tester) async {
      final scene = MenuScene(tester, const Size(840, 560), dpr: 1.25);
      const leading = ValueKey('leading'), trailing = ValueKey('trailing');
      await scene.mount(
        direction: direction,
        offset: const Offset(7, 5),
        style: const MenuStyle(
          style: Style(width: 168),
          leadingStyle: Style(width: 16),
          trailingStyle: Style(width: 16),
        ),
        items: const [
          MenuItem(
            title: '标题',
            leading: SizedBox.square(key: leading, dimension: 14),
            trailing: SizedBox.square(key: trailing, dimension: 14),
          ),
          MenuItem(title: '第二行'),
        ],
      );
      const viewport = Rect.fromLTRB(28, 34, 798, 512);
      // 前四组仅翻转，最后两组还需要把已超出安全区的触点钳回窗口。
      for (final (point, corner, expected) in const [
        (Offset(45, 52), Alignment.topLeft, Offset(52, 57)),
        (Offset(780, 52), Alignment.topRight, Offset(773, 57)),
        (Offset(45, 500), Alignment.bottomLeft, Offset(52, 495)),
        (Offset(780, 500), Alignment.bottomRight, Offset(773, 495)),
        (Offset(2, 3), Alignment.topLeft, Offset(28, 34)),
        (Offset(839, 559), Alignment.bottomRight, Offset(798, 512)),
      ]) {
        await scene.open(point);
        final root = scene.panel(0);
        expect(root.width, 168);
        expect(corner.withinRect(root), offsetMoreOrLessEquals(expected), reason: '触点 $point，面板 $root');
        expect(scene.geometry(0).origin, corner);
        scene.expectInside(viewport);
        final before = tester.getRect(find.byKey(leading));
        final after = tester.getRect(find.byKey(trailing));
        final label = tester.getRect(scene.label('标题'));
        final (left, right) = direction == TextDirection.ltr ? (before, after) : (after, before);
        expect(left.right, lessThanOrEqualTo(label.left));
        expect(right.left, greaterThanOrEqualTo(label.right));
        expect(label.center.dy, closeTo(before.center.dy, .01));
        expect(label.center.dy, closeTo(after.center.dy, .01));
        await scene.reset();
      }
    }, variant: platforms);
  }
}
