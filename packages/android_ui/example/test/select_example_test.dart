import 'package:flutter/services.dart';
import 'package:core_widgets/cores.dart' show DivElement;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show Scroll, AndroidButton, SelectState;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  final owner = find.byKey(const Key('teams-lead'));
  final partners = find.byKey(const Key('teams-partners'));
  final reset = find.byKey(const Key('teams-reset'));
  Finder remove(String name) =>
      find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.label == '移除$name');

  for (final compact in [false, true]) {
    testWidgets('版本发布：负责人不占协作名额，标签、键盘、数量门禁与重置联动 · ${compact ? "320 RTL 大字" : "桌面"}', (t) async {
      final root = await Evidence.mount(
        t,
        GalleryApp(initialPage: Exhibit.named('select'), initialDark: compact, initialRtl: compact),
        compact ? const Size(320, 760) : const Size(1200, 860),
        scale: compact ? 1.5 : 1,
      );
      final lead = t.state<SelectState<String>>(owner);
      final teams = t.state<SelectState<String>>(partners);
      final mode = compact ? 'rtl' : 'desktop';
      await t.pumpAndSettle();
      expect(lead.value, '研发');
      expect(teams.values, ['产品设计', '质量保证']);
      expect(GalleryFind.text('2 / 3'), findsOneWidget);
      expect(t.widget<AndroidButton>(reset).disabled, isTrue);
      await Evidence.save(t, root, 'm2-teams-$mode');
      await t.tap(owner);
      await t.pumpAndSettle();
      t.testTextInput.enterText('产品');
      await t.pumpAndSettle();
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      expect(lead.value, '产品设计');
      expect(t.widget<AndroidButton>(reset).disabled, isFalse);
      expect(teams.values, ['质量保证']);
      expect(remove('产品设计'), findsNothing);
      expect(GalleryFind.text('1 / 3'), findsOneWidget);

      await Scroll.reveal(t.element(partners));
      await t.pumpAndSettle();
      await t.tap(partners);
      await t.pumpAndSettle();
      expect(teams.isOpen, isTrue);
      expect(find.byKey(const ValueKey('产品设计')), findsNothing);
      t.testTextInput.enterText('支持');
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(teams.values, ['质量保证']);
      t.testTextInput.enterText('研发');
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(teams.values, ['质量保证', '研发']);
      expect(teams.isOpen, isTrue);
      t.testTextInput.enterText('市场');
      await t.pumpAndSettle();
      final option = find.byKey(const ValueKey('市场推广'));
      await t.tapAt(t.getCenter(option));
      await t.pumpAndSettle();
      expect(teams.values, ['质量保证', '研发', '市场推广']);
      expect(GalleryFind.text('3 / 3'), findsOneWidget);
      await Evidence.save(t, root, 'm2-teams-limit-$mode');
      t.testTextInput.enterText('运营');
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(teams.values, isNot(contains('运营')));
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await Scroll.reveal(t.element(remove('研发')));
      await t.pumpAndSettle();
      await t.tap(remove('研发'));
      await t.pumpAndSettle();
      expect(teams.values, ['质量保证', '市场推广']);
      expect(GalleryFind.text('2 / 3'), findsOneWidget);
      await Evidence.save(t, root, 'm2-teams-removed-$mode');
      await Scroll.reveal(t.element(reset));
      await t.pumpAndSettle();
      await t.tap(reset);
      await t.pumpAndSettle();
      expect(lead.value, '研发');
      expect(teams.values, ['产品设计', '质量保证']);
      expect(remove('产品设计'), findsOneWidget);
      expect(t.widget<AndroidButton>(reset).disabled, isTrue);
      expect(t.takeException(), isNull);
    });
  }
}
