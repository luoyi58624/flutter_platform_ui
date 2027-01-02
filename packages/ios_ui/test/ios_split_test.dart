import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  const items = <IosSidebarItem<String>>[
    .new(value: 'a', title: 'Notes'),
    .new(value: 'b', title: 'Trips', subtitle: 'Later'),
    .new(value: 'c', title: 'Locked', disabled: true),
  ];
  final field = find.byType(Input);
  final side = find.byType(IosScrollView);
  final back = find.byType(IosNavigationBarBackButton);
  final empty = find.byKey(const ValueKey('empty'));
  Finder row(String name) =>
      find.descendant(of: side, matching: find.byWidgetPredicate((w) => w is Div && w.child == name));
  Widget host(
    double width, {
    IosVersion version = .ios26,
    bool rtl = false,
    String? value,
    List<IosSidebarItem<String>> targets = items,
    ValueNotifier<String?>? model,
    ValueNotifier<String>? draft,
    ValueChanged<String?>? onChanged,
  }) {
    Components.instance = IosComponents(version: version);
    return App(
      child: IosApp(
        home: Directionality(
          textDirection: rtl ? .rtl : .ltr,
          child: Center(
            child: SizedBox(
              width: width,
              height: 482,
              child: IosNavigationSplitView<String>(
                value: value,
                modelValue: model,
                onChanged: onChanged,
                sidebarTitle: 'Folders',
                items: targets,
                sidebarWidth: 230,
                placeholder: const SizedBox.expand(key: ValueKey('empty')),
                detailBuilder: (_, id) => Center(
                  child: id == 'a' && draft != null ? Input(modelValue: draft) : Input(value: 'draft $id'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tapAt(tester.getCenter(target));
    await tester.pumpAndSettle();
  }

  for (final version in IosVersion.values) {
    testWidgets('$version 窄屏列表、详情和系统返回；禁用目标、重复进出不会二次提交', (tester) async {
      final model = ValueNotifier<String?>(null);
      addTearDown(model.dispose);
      final events = <String?>[];
      await tester.pumpWidget(host(344, model: model, onChanged: events.add, version: version));
      await tester.pumpAndSettle();
      expect(empty, findsNothing);
      expect(field, findsNothing);
      expect(side, findsOneWidget);
      await tap(tester, row('Locked'));
      expect(events, isEmpty);
      await tap(tester, row('Trips'));
      expect(tester.state<InputState>(field).text, 'draft b');
      expect(side, findsNothing);
      expect(model.value, 'b');
      await tap(tester, back);
      expect(events, ['b', null]);
      expect(field, findsNothing);
      await tap(tester, row('Notes'));
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(events, ['b', null, 'a', null]);
      expect(side, findsOneWidget);
      expect(field, findsNothing);
    });
  }
  testWidgets('按父级宽度切换两栏，保留选中目标、草稿和选区；重排不借用上一目标的状态', (tester) async {
    final model = ValueNotifier<String?>(null);
    addTearDown(model.dispose);
    final notes = ValueNotifier('draft a');
    addTearDown(notes.dispose);
    final changes = <String?>[];
    Future<void> resize(double width, {bool reverse = false}) async {
      await tester.pumpWidget(
        host(
          width,
          model: model,
          draft: notes,
          onChanged: changes.add,
          targets: reverse ? items.reversed.toList() : items,
        ),
      );
      await tester.pumpAndSettle();
    }

    await resize(744);
    expect(empty, findsOneWidget);
    expect(tester.getSize(side).width, 230);
    await tap(tester, row('Notes'));
    expect(back, findsNothing);
    await tap(tester, field);
    tester.testTextInput.enterText('keep this');
    await tester.pumpAndSettle();
    final draft = tester.state<InputState>(field);
    draft.setSelection(const .new(baseOffset: 1, extentOffset: 5));
    await tester.pumpAndSettle();
    final selection = draft.selection;
    for (final w in [679.0, 680.0, 370.0, 760.0]) {
      await resize(w, reverse: w >= 680);
      expect(tester.state(field), same(draft));
      expect(draft.text, 'keep this');
      expect(draft.selection, selection);
      expect(side, w < 680 ? findsNothing : findsOneWidget);
      expect(back, w < 680 ? findsOneWidget : findsNothing);
    }
    expect(changes, ['a']);
    await tap(tester, row('Trips'));
    expect(tester.state<InputState>(field).text, 'draft b');
    expect(changes, ['a', 'b']);
    model.value = 'c';
    await tester.pumpAndSettle();
    expect(empty, findsOneWidget);
    expect(model.value, 'c');
  });

  testWidgets('从 RTL 起始边缘返回，取消保持详情；宽屏侧栏位于阅读起点', (tester) async {
    final model = ValueNotifier<String?>('b');
    addTearDown(model.dispose);
    await tester.pumpWidget(host(350, model: model, rtl: true));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(IosNavigationSplitView<String>));
    for (final accept in [false, true]) {
      final drag = await tester.startGesture(rect.topRight.translate(-4, 105));
      await drag.moveBy(const .new(-38, 0));
      await tester.pump();
      await drag.moveBy(const .new(-184, 0));
      await tester.pump();
      expect(tester.getCenter(field).dx, lessThan(rect.center.dx - 140));
      if (accept) {
        await drag.up();
      } else {
        await drag.cancel();
      }
      await tester.pumpAndSettle();
      expect(model.value, accept ? isNull : 'b');
    }
    await tester.pumpWidget(host(736, model: model, rtl: true));
    await tester.pumpAndSettle();
    expect(tester.getCenter(side).dx, greaterThan(tester.getCenter(empty).dx));
  });

  testWidgets('千项侧栏只构建可见行，外部切换、重排会显露当前项，手动滚动不切页', (tester) async {
    final targets = List<IosSidebarItem<String>>.generate(1000, (i) => .new(value: '$i', title: 'Folder $i'));
    final model = ValueNotifier<String?>('951');
    addTearDown(model.dispose);
    await tester.pumpWidget(host(740, model: model, targets: targets));
    await tester.pumpAndSettle();
    expect(row('Folder 951').hitTestable(), findsOneWidget);
    expect(find.byType(ListTile).evaluate().length, lessThan(44));
    model.value = '12';
    await tester.pumpAndSettle();
    expect(row('Folder 12').hitTestable(), findsOneWidget);
    await tester.pumpWidget(host(740, model: model, targets: targets.reversed.toList()));
    await tester.pumpAndSettle();
    expect(row('Folder 12').hitTestable(), findsOneWidget);
    await tester.drag(side, const .new(0, 216));
    await tester.pumpAndSettle();
    expect(model.value, '12');
    expect(tester.state<InputState>(field).text, 'draft 12');
  });

  testWidgets('外部快速切换或移除目标，不会由旧页面退场清空新值', (tester) async {
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    await tester.pumpWidget(host(332, model: model));
    await tester.pumpAndSettle();
    for (final id in ['b', null, 'a', 'b']) {
      model.value = id;
      await tester.pump();
      await tester.pump(const .new(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(model.value, 'b');
    expect(tester.state<InputState>(field).text, 'draft b');
    await tester.pumpWidget(host(332, model: model, targets: [items.first]));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(side, findsOneWidget);
    expect(model.value, 'b');
    await tap(tester, row('Notes'));
    expect(model.value, 'a');
  });
}
