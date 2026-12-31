import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart' show Color, GlobalKey, Offset, RepaintBoundary, Size;
import 'package:flutter/rendering.dart' show RenderBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:m2_example/src/examples/more_button.dart';
import 'package:android_ui/android_ui.dart';

import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  final preview = find.byType(MoreButtonExample);
  final menu = find.byType(AndroidMenu);
  Finder check(bool checked) => find.descendant(
    of: menu,
    matching: find.byWidgetPredicate(
      (w) => w is Icon && w.child == (checked ? Icons.check_box : Icons.check_box_outline_blank),
    ),
  );
  Finder count(int n) => find.byWidgetPredicate((w) => w is Div && w.child == '点击次数：$n');

  // 最长标题随宿主排版变化。两端各 16、勾选槽 48、间隔 12，与外层示例宽度无关。
  double expectedWidth(WidgetTester t) {
    final title = find.descendant(
      of: menu,
      matching: find.byWidgetPredicate((w) => w is Text && w.data == 'Material UI'),
    );
    final width = t.renderObject<RenderBox>(title).getMaxIntrinsicWidth(double.infinity);
    return (width + 92).clamp(196.0, 280.0);
  }

  Future<void> open(WidgetTester t) async {
    await t.tap(find.byType(AndroidMoreButton));
    await t.pumpAndSettle();
    expect(menu, findsOneWidget);
    expect(check(true), findsOneWidget);
    expect(check(false), findsOneWidget);
    expect(t.takeException(), isNull);
  }

  for (final dark in [false, true]) {
    testWidgets('顶栏更多菜单：同一组 M2 按钮切换色板和圆角，保留点击次数与选中位置（暗色：$dark）', (t) async {
      final key = await Evidence.mount(
        t,
        GalleryApp(initialPage: Exhibit.named('more_button'), initialDark: dark),
        const .new(1100, 840),
      );
      final elevated = find.byWidgetPredicate((w) => w is AndroidButton && w.child == 'Elevated');
      final original = t.element(elevated);
      Color primary() => Div.of(t.element(elevated)).primary;
      double rounded() => Div.of(t.element(elevated)).getVar<ButtonThemeData>(Tokens.button)!.rounded!;
      final initial = primary();
      expect(rounded(), 6);
      final rect = t.getRect(preview);
      final region = rect.topLeft & const .new(390, 240);
      final prefix = dark ? 'm2-more-dark' : 'm2-more';
      expect(rect.width, 390);
      expect(count(0), findsOneWidget);
      await open(t);
      final panel = t.getRect(menu);
      expect(panel.width, closeTo(expectedWidth(t), .01));
      expect(panel.height, 112);
      expect(panel.topRight, rect.topRight + const .new(-4, 4));
      expect(t.getCenter(check(true)), panel.topRight + const .new(-40, 32));
      expect(t.getCenter(check(false)), panel.topRight + const .new(-40, 80));
      await Evidence.save(t, key, prefix, region: region);
      if (!dark) await Evidence.save(t, key, 'm2-more-page');
      await t.tapAt(t.getCenter(check(false)));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(t.element(elevated), same(original));
      expect(primary(), isNot(initial));
      expect(rounded(), 4);
      await t.tap(elevated);
      await t.pumpAndSettle();
      expect(count(1), findsOneWidget);
      await open(t);
      expect(t.getRect(menu), panel);
      expect(t.getCenter(check(true)), panel.topRight + const .new(-40, 80));
      expect(t.getCenter(check(false)), panel.topRight + const .new(-40, 32));
      if (!dark) await Evidence.save(t, key, 'm2-more-switched', region: region);
      await t.tapAt(t.getCenter(check(false)));
      await t.pumpAndSettle();
      expect(t.element(elevated), same(original));
      expect(primary(), initial);
      expect(rounded(), 6);
      expect(count(1), findsOneWidget);
      await t.tap(find.byWidgetPredicate((w) => w is AndroidButton && w.child == 'Elevated'));
      await t.pumpAndSettle();
      expect(count(2), findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('Android 1256px / 3.5：预览只显示两列按钮时，菜单仍然按内容定宽并贴右上角', (t) async {
    const ratio = 3.5;
    const size = Size(1256, 2760);
    t.view
      ..devicePixelRatio = ratio
      ..physicalSize = size
      ..padding = const FakeViewPadding(top: 140);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: GalleryApp(initialPage: Exhibit.named('more_button')),
      ),
    );
    await t.pumpAndSettle();
    final area = t.getRect(preview);
    expect(area.width, closeTo(size.width / ratio - 32, .01));
    for (final selected in [false, true]) {
      await open(t);
      final box = t.getRect(menu);
      expect(box.width, closeTo(expectedWidth(t), .01));
      expect(box.width, lessThan(area.width - 8));
      expect(box.height, closeTo(112, .01));
      expect(box.right, closeTo(area.right - 4, .01));
      expect(box.top, closeTo(area.top + 4, .01));
      expect(t.getCenter(check(true)).dy, closeTo(box.top + (selected ? 80 : 32), .01));
      if (!selected) {
        await Evidence.save(t, key, 'm2-more-mobile', region: Offset.zero & (size / ratio), pixelRatio: ratio);
      }
      await t.tapAt(t.getCenter(check(false)));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
    }
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('窄屏 RTL 1.5 倍字号：末端对齐，框在左侧，面板不越界', (t) async {
    final key = await Evidence.mount(
      t,
      GalleryApp(initialPage: Exhibit.named('more_button'), initialDark: true, initialRtl: true),
      const .new(320, 760),
      scale: 1.5,
    );
    await open(t);
    final box = t.getRect(menu);
    final example = t.getRect(preview);
    expect(box.left, example.left + 4);
    expect(box.width, closeTo(expectedWidth(t), .01));
    expect(box.right, lessThanOrEqualTo(example.right - 4));
    expect(t.getCenter(check(true)).dx, box.left + 40);
    expect(t.getCenter(check(false)).dx, box.left + 40);
    expect(box.height, greaterThanOrEqualTo(112));
    await Evidence.save(t, key, 'm2-more-large-rtl');
    await t.tapAt(t.getCenter(check(false)));
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(.android));
}
