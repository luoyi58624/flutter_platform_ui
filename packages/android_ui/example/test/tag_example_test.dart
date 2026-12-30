import 'package:core_widgets/cores.dart' show DivElement;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show Scroll, AndroidTagGroup;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  final filters = find.byKey(const Key('travel-filters'));
  final cities = find.byKey(const Key('travel-cities'));
  final reset = find.byKey(const Key('travel-reset'));
  Finder remove(String name) =>
      find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.label == '移除$name');

  for (final compact in [false, true]) {
    testWidgets('旅行偏好与候选城市交叉筛选，可撤回移除与清空结果 · ${compact ? '320 RTL 大字' : '桌面'}', (t) async {
      final root = await Evidence.mount(
        t,
        GalleryApp(initialPage: Exhibit.named('tag'), initialDark: compact, initialRtl: compact),
        compact ? const Size(320, 760) : const Size(1240, 920),
        scale: compact ? 1.5 : 1,
      );
      await t.pumpAndSettle();
      final preferences = t.widget<AndroidTagGroup<String>>(filters).modelValue!;
      final candidates = t.widget<AndroidTagGroup<String>>(cities).modelValue!;
      final original = t.widget(cities);
      final initial = GalleryFind.text('推荐：杭州、苏州、无锡');
      expect(initial, findsOneWidget);
      await t.tap(find.byKey(const Key('山林')));
      await t.pumpAndSettle();
      expect(preferences.value, ['湖泊', '山林']);
      expect(t.widget(cities), same(original));
      expect(GalleryFind.text('推荐：杭州'), findsOneWidget);
      await t.tap(remove('杭州'));
      await t.pumpAndSettle();
      expect(candidates.value, ['苏州', '宁波', '无锡']);
      expect(GalleryFind.text('暂无匹配，请调整偏好'), findsOneWidget);
      await Evidence.save(t, root, compact ? 'm2-tag-filtered-rtl' : 'm2-tag-filtered');
      await Scroll.reveal(t.element(reset));
      await t.pumpAndSettle();
      await t.tap(reset);
      await t.pumpAndSettle();
      expect(preferences.value, ['湖泊']);
      expect(candidates.value, ['杭州', '苏州', '宁波', '无锡']);
      expect(initial, findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
