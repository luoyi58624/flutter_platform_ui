import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

import '../../../../div/support/el_finders.dart' show ElTextFinders;
import '../../../../div/support/el_test_app.dart';

class _LabelScope extends InheritedWidget {
  // ignore: prefer_const_constructors_in_immutables
  _LabelScope({required this.label, required super.child});

  final String label;

  static String of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_LabelScope>()!.label;

  @override
  bool updateShouldNotify(_LabelScope oldWidget) => label != oldWidget.label;
}

GlobalKey<ScrollState> _setup(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(320, 240);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final controller = GlobalKey<ScrollState>();
  return controller;
}

Widget _scroll(GlobalKey<ScrollState> controller, Widget sliver) =>
    Scroll(keepOffset: false, key: controller, children: [sliver]);

Map<Element, Widget> _stateWrappers(Element item) {
  final result = <Element, Widget>{};
  item.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is VirtualList) return false;
    if (widget is TickerMode || widget is HeroMode || widget is Focus) {
      result[element] = widget;
    }
    return true;
  });
  return result;
}

List<int> _semanticIndices(WidgetTester tester) {
  final result = <int>[];
  void visit(SemanticsNode node) {
    if (node.indexInParent case final index?) result.add(index);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.getSemantics(find.byType(Scroll)));
  return result;
}

void main() {
  testWidgets('活跃槽换绑只更新索引语义，静态业务及状态包装保持身份', (tester) async {
    final controller = _setup(tester);
    final semantics = tester.ensureSemantics();
    final previous = debugOnRebuildDirtyWidget;
    try {
      final keys = <Key>[];
      final bindings = <ValueListenable<int>>[];
      await tester.pumpWidget(
        ElTestApp(
          home: _scroll(
            controller,
            VirtualList.recycler(
              scrollCacheExtent: const .pixels(0),
              itemCount: 20,
              maxRecycledItems: 0,
              itemBuilder: (_, index) {
                bindings.add(index);
                final key = UniqueKey();
                keys.add(key);
                return Div(
                  key: key,
                  style: .new(height: 240),
                  child: Div(
                    style: .new(alignment: .center),
                    child: Text('展示数据相同'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(keys, hasLength(1));
      final finder = find.byKey(keys.single);
      final element = tester.element(finder);
      final widget = element.widget;
      final render = tester.renderObject(finder);
      final wrappers = _stateWrappers(element);
      expect(wrappers, hasLength(3));
      expect(_semanticIndices(tester), [0]);

      final rebuilt = <Element>{};
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        previous?.call(element, builtOnce);
        rebuilt.add(element);
      };

      for (final index in [1, 2, 3]) {
        rebuilt.clear();
        controller.currentState!.jumpTo(index * 240);
        await tester.pump();
        expect(controller.currentState!.offset, index * 240);
        expect(bindings.single.value, index);
        expect(keys, hasLength(1));
        expect(tester.element(finder), same(element));
        expect(tester.widget(finder), same(widget));
        expect(tester.renderObject(finder), same(render));
        final after = _stateWrappers(element);
        expect(after.keys, unorderedEquals(wrappers.keys));
        for (final entry in wrappers.entries) {
          expect(after[entry.key], same(entry.value));
        }
        expect(rebuilt.where(wrappers.containsKey), isEmpty);
        expect(rebuilt, isNot(contains(element)));
        expect(_semanticIndices(tester), [index], reason: '保留外层状态包装后，无障碍序号仍须立即换绑。');
        expect(find.elText('展示数据相同').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
    } finally {
      debugOnRebuildDirtyWidget = previous;
      semantics.dispose();
    }
  });

  testWidgets('稳定父配置下 itemBuilder 继承依赖变化仍更新，同槽保留节点', (tester) async {
    final controller = _setup(tester);
    final label = ValueNotifier('旧环境');
    addTearDown(label.dispose);
    var factoryCalls = 0;
    final itemKey = UniqueKey();
    final sliver = VirtualList.recycler(
      scrollCacheExtent: const .pixels(0),
      itemCount: 20,
      itemBuilder: (context, _) {
        factoryCalls++;
        return Div(key: itemKey, style: .new(height: 240), child: Text(_LabelScope.of(context)));
      },
    );
    final scroll = _scroll(controller, sliver);
    await tester.pumpWidget(
      ElTestApp(
        home: ValueListenableBuilder<String>(
          valueListenable: label,
          child: scroll,
          builder: (_, value, child) => _LabelScope(label: value, child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(factoryCalls, 1);
    expect(find.elText('旧环境'), findsOneWidget);
    final element = tester.element(find.byKey(itemKey));
    final render = tester.renderObject(find.byKey(itemKey));

    label.value = '新环境';
    await tester.pump();
    expect(tester.widget(find.byType(Scroll)), same(scroll));
    expect(tester.widget(find.byWidgetPredicate((widget) => widget is VirtualList)), same(sliver));
    expect(factoryCalls, 2);
    expect(find.elText('旧环境'), findsNothing);
    expect(find.elText('新环境'), findsOneWidget);
    expect(tester.element(find.byKey(itemKey)), same(element));
    expect(tester.renderObject(find.byKey(itemKey)), same(render));
    expect(controller.currentState!.offset, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
  });

  testWidgets('父级改变条目数或构建器时内容按新数据重建，状态包装不逐层更新', (tester) async {
    final controller = _setup(tester);
    final records = ValueNotifier(List.generate(20, (index) => 'a$index'));
    addTearDown(records.dispose);
    var notifications = 0;
    final listened = <ValueListenable<int>>{};
    // 同一个构建器读取外部数据：父级刷新时仍须重新调用并通知 index，不能因为构建器相同而保留旧记录。
    Widget stable(BuildContext context, ValueListenable<int> index) {
      if (listened.add(index)) index.addListener(() => notifications++);
      return ValueListenableBuilder<int>(
        valueListenable: index,
        builder: (_, value, _) => Div(style: .new(height: 60), child: Text(records.value[value])),
      );
    }

    Widget Function(BuildContext, ValueListenable<int>) builder = stable;
    late StateSetter setOuter;
    await tester.pumpWidget(
      ElTestApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setOuter = setState;
            return ValueListenableBuilder<List<String>>(
              valueListenable: records,
              builder: (_, list, _) => _scroll(
                controller,
                VirtualList.recycler(scrollCacheExtent: const .pixels(0), itemCount: list.length, itemBuilder: builder),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.elText('a0'), findsOneWidget);
    expect(find.elText('a3'), findsOneWidget);
    expect(find.elText('a4'), findsNothing);
    final first = tester.element(find.elText('a0'));
    final wrappers = _stateWrappers(first);
    expect(wrappers, hasLength(3));

    final previous = debugOnRebuildDirtyWidget;
    final rebuilt = <Element>{};
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      previous?.call(element, builtOnce);
      rebuilt.add(element);
    };
    try {
      notifications = 0;
      records.value = ['new', ...records.value];
      await tester.pump();
      expect(find.elText('new'), findsOneWidget);
      expect(find.elText('a0'), findsOneWidget);
      expect(find.elText('a3'), findsNothing);
      expect(notifications, 4, reason: '父级刷新时每个活跃条目的 index 都要通知。');
      final after = _stateWrappers(tester.element(find.elText('new')));
      expect(after.keys, unorderedEquals(wrappers.keys));
      for (final entry in wrappers.entries) {
        expect(after[entry.key], same(entry.value));
      }
      expect(rebuilt.where(wrappers.containsKey), isEmpty);

      rebuilt.clear();
      setOuter(
        () => builder = (_, index) => ValueListenableBuilder<int>(
          valueListenable: index,
          builder: (_, value, _) => Div(style: .new(height: 60), child: Text('b$value')),
        ),
      );
      await tester.pump();
      expect(find.elText('new'), findsNothing);
      expect(find.elText('b0'), findsOneWidget);
      expect(find.elText('b3'), findsOneWidget);
      final swapped = _stateWrappers(tester.element(find.elText('b0')));
      expect(swapped.keys, unorderedEquals(wrappers.keys));
      expect(rebuilt.where(wrappers.containsKey), isEmpty);
      expect(tester.takeException(), isNull);
    } finally {
      debugOnRebuildDirtyWidget = previous;
    }
    await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
  });

  testWidgets('切换重绘边界与语义索引开关时更新已挂载条目', (tester) async {
    final controller = _setup(tester);
    final semantics = tester.ensureSemantics();
    try {
      Widget page({required bool boundaries, required bool indexes}) => ElTestApp(
        home: _scroll(
          controller,
          VirtualList.recycler(
            scrollCacheExtent: const .pixels(0),
            itemCount: 20,
            addRepaintBoundaries: boundaries,
            addSemanticIndexes: indexes,
            itemBuilder: (_, index) => ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (_, value, _) => Div(style: .new(height: 240), child: Text('item $value')),
            ),
          ),
        ),
      );
      bool boundary() {
        RenderObject? node = tester.renderObject(find.elText('item 0'));
        while (node != null && node is! RenderRepaintBoundary) {
          node = node.parent;
        }
        return node!.isRepaintBoundary;
      }

      await tester.pumpWidget(page(boundaries: true, indexes: true));
      await tester.pumpAndSettle();
      expect(_semanticIndices(tester), [0]);
      expect(boundary(), isTrue);

      await tester.pumpWidget(page(boundaries: false, indexes: false));
      await tester.pump();
      expect(find.elText('item 0'), findsOneWidget);
      expect(_semanticIndices(tester), isEmpty);
      expect(boundary(), isFalse);

      await tester.pumpWidget(page(boundaries: true, indexes: true));
      await tester.pump();
      expect(_semanticIndices(tester), [0]);
      expect(boundary(), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
    } finally {
      semantics.dispose();
    }
  });
}
