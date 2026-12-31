import 'package:android_ui/android_ui.dart' show AndroidComponents;
import 'package:core_widgets/base_widgets.dart' show App, Components, Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:docs/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart' show CupertinoToolbar;

import 'ios_preview.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const .new(359, 789);
    addTearDown(tester.view.reset);
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(const App(child: ExampleGallery()));
    await tester.tapLabel('iOS');
    await tester.tap(find.bySubtype<Input>());
    await tester.pump();
  }

  Future<void> search(WidgetTester tester, String query) async {
    tester.testTextInput.enterText(query);
    await tester.pumpAndSettle();
  }

  testWidgets('手机目录中的 iOS 示例按文档主题分组，支持空格搜索页面名', (tester) async {
    await open(tester);
    await search(tester, 'More examples');
    expect(tester.label('No matching examples'), findsOneWidget);
    await search(tester, 'Navigation');
    for (final name in [
      'Slide between tabs',
      'Field journal',
      'Postcard tools',
    ]) {
      expect(tester.label(name), findsOneWidget);
    }
    expect(tester.label('Sound settings'), findsNothing);
    await search(tester, 'Split view');
    expect(tester.label('Field journal'), findsOneWidget);
    expect(tester.label('1 example'), findsOneWidget);
    await search(tester, 'Buttons & controls');
    expect(tester.label('Sound settings'), findsOneWidget);
    expect(tester.label('Time window'), findsOneWidget);
  });

  testWidgets('手机目录进入明信片和声音设置，栏外释放仍只提交起手组', (tester) async {
    await open(tester);
    final gallery = tester.state<NavigatorState>(find.byType(Navigator));
    final lens = find.byWidgetPredicate(
      (w) =>
          w is Div &&
          w.style?.gradient != null &&
          w.style?.backdropFilter != null,
    );

    await search(tester, 'Toolbar');
    await tester.tapLabel('Postcard tools');
    final warm = tester.getCenter(tester.label('Warm'));
    final cool = tester.getCenter(tester.label('Cool'));
    final grid = tester.getCenter(tester.label('Grid'));
    final drag = await tester.startGesture(warm);
    await drag.moveTo(grid.translate(0, -185));
    await tester.pumpAndSettle();
    expect(tester.getCenter(lens).dx, inInclusiveRange(cool.dx, cool.dx + 9));
    expect(tester.label('Dusk'), findsOneWidget);
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.label('Dawn'), findsOneWidget);
    final bar = tester.widget<CupertinoToolbar>(find.byType(CupertinoToolbar));
    expect(bar.items.last.selected, isFalse);

    gallery.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.bySubtype<Input>());
    await tester.pump();
    await search(tester, 'Sound settings');
    await tester.tapLabel('Sound settings');
    final bell = tester.label('Bell');
    final echo = tester.label('Echo');
    final version = tester.label('iOS 26');
    final change = await tester.startGesture(tester.getCenter(bell));
    await change.moveTo(tester.getCenter(echo).translate(0, -145));
    await tester.pumpAndSettle();
    expect(tester.getCenter(lens).dx, closeTo(tester.getCenter(echo).dx, .5));
    expect(tester.widget<Div>(bell).selected, isTrue);
    await change.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(echo).selected, isTrue);
    expect(tester.widget<Div>(version).selected, isTrue);
    expect(lens, findsNothing);
  });
}
