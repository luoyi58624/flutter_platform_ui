import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show TreeEvent;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../../../../support/semantics.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: ScrollConfiguration(
    behavior: const ScrollBehavior().copyWith(overscroll: false, scrollbars: false),
    child: TestFrame(child: TestBox(width: 240, height: 160, child: child)),
  ),
);

Finder _row(Object value) => find.byKey(ValueKey<Object>(value));

// 测试内容由树的 builder 根据 value 提供。
final _builders = <Object, WidgetBuilder>{};
Widget? _content(BuildContext context, TreeItem node) => _builders[node.value]?.call(context);

TreeItem _node(Object value, {List<TreeItem> children = const [], double? width, WidgetBuilder? builder}) {
  if (builder != null) {
    _builders[value] = builder;
  } else if (width != null) {
    _builders[value] = (_) => TestBox(width: width, child: Text('node $value'));
  } else {
    _builders.remove(value);
  }
  return TreeItem(value: value, label: 'node $value', children: children);
}

Future<void> _pump(WidgetTester tester, TreeController controller, {TreeEvent? event}) =>
    tester.pumpWidget(_host(Tree(builder: _content, controller: controller, event: event ?? const TreeEvent())));

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);
  setUp(_builders.clear);

  testWidgets('滚动状态只跟随实际挂载的树，替换数据控制器或卸载后不保留旧引用', (tester) async {
    final first = TreeController(items: .generate(20, (i) => _node(i, width: 600)));
    final second = TreeController(items: [_node('short')]);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    expect(first.scrollState, isNull);
    await _pump(tester, first);
    final state = tester.state<ScrollState>(find.byType(Scroll));
    expect(first.scrollState, same(state));
    await state.scrollTo(x: 100, y: 200);
    expect(first.scrollState!.offset2D, const Offset(100, 200));
    await _pump(tester, second);
    await tester.pumpAndSettle();
    expect(first.scrollState, isNull);
    expect(second.scrollState, same(state));
    expect(second.scrollState!.offset2D, Offset.zero);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(second.scrollState, isNull);
  });

  test('样式支持局部复制、数值尺寸和显式清空高度', () {
    const row = Style(color: Color(0xff123456));
    const style = TreeStyle(height: 120, row: row);
    final copied = style.copyWith(height: null, rowHeight: 40, indent: 20);
    expect(copied.height, isNull);
    expect(copied.rowHeight, 40);
    expect(copied.indent, 20);
    expect(identical(copied.row, row), isTrue);
    expect(style.height, 120);
  }, timeout: const Timeout(Duration(seconds: 1)));

  test('展开投影保留深度、隐藏选择和后代展开状态，替换数据清理失效值', () {
    final controller = TreeController(
      items: [
        _node(
          'root',
          children: [
            _node('branch', children: [_node('leaf')]),
          ],
        ),
      ],
      expandedKeys: ['root', 'branch'],
      selectedKey: 'leaf',
    );
    addTearDown(controller.dispose);
    expect(controller.visibleNodes.map((row) => row.depth), [0, 1, 2]);
    final projection = controller.visibleNodes;
    controller.selectedKey = 'branch';
    expect(identical(projection, controller.visibleNodes), isTrue);
    controller.selectedKey = 'leaf';
    controller.collapse('root');
    expect(controller.visibleNodes.length, 1);
    expect(controller.selectedKey, 'leaf');
    controller.expand('root');
    expect(controller.visibleNodes.length, 3);
    controller.items = [
      _node('root', children: [_node('new')]),
    ];
    expect(controller.expandedKeys, {'root'});
    expect(controller.selectedKey, isNull);
    expect(controller.visibleNodes.map((row) => row.node.value), ['root', 'new']);
  }, timeout: const Timeout(Duration(seconds: 1)));

  test('替换节点实例后按 value 保留选择和展开，变成叶子的分支不再展开', () {
    final controller = TreeController(
      items: [
        _node(
          'root',
          children: [
            _node('branch', children: [_node('leaf')]),
          ],
        ),
      ],
      expandedKeys: ['root', 'branch', 'leaf', 'missing'],
      selectedKey: 'branch',
    );
    addTearDown(controller.dispose);
    expect(controller.expandedKeys, {'root', 'branch'});
    expect(controller.visibleNodes, hasLength(3));

    const branch = TreeItem(value: 'branch', label: '新标签');
    const root = TreeItem(value: 'root', children: [branch]);
    controller.items = [root];

    expect(controller.selectedNode, same(branch));
    expect(controller.nodeFor('branch'), same(branch));
    expect(controller.parentOf('branch'), same(root));
    expect(controller.visibleIndexOf('branch'), 1);
    expect(controller.visibleIndexOf('leaf'), isNull);
    expect(controller.expandedKeys, {'root'});
    controller.expand('branch');
    expect(controller.isExpanded('branch'), isFalse);
  }, timeout: const Timeout(Duration(seconds: 1)));

  test('相邻目录交替展开，隐藏下标不能指向接替行，旧行快照不被篡改', () {
    final data = TreeController(
      items: const [
        TreeItem(
          value: 'a',
          children: [
            TreeItem(value: 0, leading: IconData(1)),
            TreeItem(value: 1),
          ],
        ),
        TreeItem(value: 'b', children: [TreeItem(value: 2), TreeItem(value: 3)]),
        TreeItem(value: 'c'),
      ],
      expandedKeys: ['a'],
    );
    addTearDown(data.dispose);
    final before = data.visibleNodes;
    expect(data.visibleIndexOf(1), 2);
    expect(data.visibleIndexOf(3), isNull);
    expect(data.reservesLeading(1), isTrue);
    expect(data.reservesLeading(2), isFalse);
    expect(data.reservesLeading('a'), isFalse);
    data.expandedKeys = ['b'];
    expect(data.visibleIndexOf(1), isNull);
    expect(data.visibleIndexOf(0), isNull);
    expect(data.visibleIndexOf(2), 2);
    expect(data.visibleIndexOf(3), 3);
    expect(data.visibleIndexOf('c'), 4);
    expect(before.map((r) => r.node.value), ['a', 0, 1, 'b', 'c']);
    expect(() => before.clear(), throwsUnsupportedError);

    data.expandAll();
    expect(data.visibleIndexOf(3), 5);
    data.collapseAll();
    expect(data.visibleIndexOf(3), isNull);
    expect(data.visibleIndexOf('c'), 2);
    expect(data.parentOf(3), data.nodeFor('b'));
    data.items = const [TreeItem(value: 'b', leading: IconData(2)), TreeItem(value: 3)];
    expect(data.reservesLeading(3), isTrue);
    expect(data.parentOf(3), isNull);
    expect(data.visibleIndexOf(3), 1);
    expect(data.visibleIndexOf('a'), isNull);
  });

  test('重复值和循环节点在赋值时拒绝，保留原数据', () {
    final controller = TreeController(items: [_node('ok')]);
    addTearDown(controller.dispose);
    expect(() => controller.items = [_node('x'), _node('x')], throwsArgumentError);
    expect(
      () => controller.items = [
        _node('x', children: [_node('x')]),
      ],
      throwsArgumentError,
    );
    final children = <TreeItem>[];
    final cycle = _node('cycle', children: children);
    children.add(cycle);
    expect(() => controller.items = [cycle], throwsArgumentError);
    expect(controller.items.single.value, 'ok');
  }, timeout: const Timeout(Duration(seconds: 1)));

  test('深层目录使用迭代投影，不递归耗尽调用栈', () {
    var node = _node(3000);
    for (var index = 2999; index >= 0; index--) {
      node = _node(index, children: [node]);
    }
    final controller = TreeController(items: [node])..expandAll();
    addTearDown(controller.dispose);
    expect(controller.visibleNodes.length, 3001);
    expect(controller.visibleNodes.last.depth, 3000);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('一万个节点只构建视口和两行缓存，直接跳转不构建中间行', (tester) async {
    final built = <int>[];
    final controller = TreeController(
      items: List.generate(
        10000,
        (index) => _node(
          index,
          builder: (_) {
            built.add(index);
            return Text('row $index');
          },
        ),
      ),
    );
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    expect(built.length, lessThan(12));
    expect(_row(0), findsOneWidget);
    expect(_row(5000), findsNothing);
    built.clear();
    controller.scrollState!.jumpTo(5000 * 32);
    await tester.pump();
    expect(_row(5000), findsOneWidget);
    expect(_row(0), findsNothing);
    expect(built.length, lessThan(16));
    expect(built.every((index) => index >= 4998 && index <= 5007), isTrue);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('箭头只展开分支，整行空白选择节点，收起后卸载后代', (tester) async {
    var childBuilds = 0;
    final selections = <Object?>[];
    final expansions = <bool>[];
    final controller = TreeController(
      items: [
        TreeItem(
          value: 'root',
          label: 'root',
          children: [
            _node(
              'leaf',
              builder: (_) {
                childBuilds++;
                return const Text('leaf');
              },
            ),
          ],
        ),
      ],
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      event: TreeEvent(
        onSelected: (node) => selections.add(node.value),
        onExpansionChanged: (_, expanded) => expansions.add(expanded),
      ),
    );
    expect(childBuilds, 0);
    final arrow = find.descendant(
      of: _row('root'),
      matching: find.byWidgetPredicate((widget) => widget is Div && widget.semantics?.properties.button == true),
    );
    await tester.tap(arrow);
    // 箭头注册了双击以隔离父行，单击按现有多击规则等待判定窗口。
    await tester.pump(kDoubleTapTimeout);
    expect(_row('leaf'), findsOneWidget);
    expect(selections, isEmpty);
    expect(expansions, [true]);
    final rect = tester.getRect(_row('leaf'));
    await tester.tapAt(Offset(rect.right - 10, rect.center.dy));
    await tester.pump();
    expect(controller.selectedKey, 'leaf');
    expect(selections, ['leaf']);
    expect(tester.getSize(_row('root')).width, 240);
    await tester.tap(arrow);
    await tester.pump(kDoubleTapTimeout);
    expect(_row('leaf'), findsNothing);
    expect(controller.selectedKey, 'leaf');
    expect(expansions, [true, false]);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('宽节点自然测量，横移后命中正确，收起后修正双轴范围', (tester) async {
    final controller = TreeController(
      items: [_node('root', children: List.generate(100, (i) => _node(i, width: i == 99 ? 800 : 50)))],
      expandedKeys: ['root'],
    );
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    await controller.scrollState!.scrollToEnd();
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, greaterThan(600));
    final before = tester.getTopLeft(_row(99)).dx;
    await controller.scrollState!.scrollTo(x: 200);
    await tester.pump();
    expect(tester.getTopLeft(_row(99)).dx, closeTo(before - 200, 0.01));
    final viewport = tester.getRect(find.byType(Tree));
    await tester.tapAt(Offset(viewport.center.dx, tester.getCenter(_row(99)).dy));
    await tester.pump();
    expect(controller.selectedKey, 99);
    controller.collapse('root');
    await tester.pump();
    await tester.pump();
    expect(controller.scrollState!.offset2D.dx, 0);
    expect(controller.scrollState!.offset, 0);
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    expect(controller.scrollState!.maxScrollExtent, 0);
    expect(_row('root'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  for (final rtl in [false, true]) {
    testWidgets('深层目录从阅读起点显示，End、Home 和横滚按实际方向露出标签 rtl=$rtl', (tester) async {
      TreeItem file = _node(5);
      for (var i = 4; i >= 0; i--) {
        file = _node(i, children: [file]);
      }
      final focus = FocusNode();
      final data = TreeController(items: [file], focusNode: focus)..expandAll();
      addTearDown(focus.dispose);
      addTearDown(data.dispose);
      await tester.pumpWidget(
        _host(
          Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: Tree(
              controller: data,
              builder: (context, node) => SizedBox(key: ValueKey('label${node.value}'), width: 80, height: 24),
              style: const TreeStyle(indent: 96, row: Style(textOverflow: .ellipsis)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tree = find.byType(Tree);
      final viewport = tester.getRect(tree);
      final scroll = data.scrollState!;
      final sign = rtl ? 1.0 : -1.0;
      void checkVisible(int key) {
        final label = tester.getRect(find.byKey(ValueKey('label$key'), skipOffstage: false));
        expect(label.left, greaterThanOrEqualTo(viewport.left - .01));
        expect(label.right, lessThanOrEqualTo(viewport.right + .01));
      }

      expect(scroll.dimensionsOf(.horizontal)!.max, greaterThan(240));
      checkVisible(0);
      await tester.sendEventToBinding(
        PointerScrollEvent(position: tester.getCenter(tree), scrollDelta: .new(-sign * 90, 0)),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset2D.dx, greaterThan(0));
      await scroll.scrollTo(x: 0);
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(data.selectedKey, 5);
      checkVisible(5);

      final fileOffset = scroll.offset2D.dx;
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(data.selectedKey, 0);
      expect(scroll.offset2D.dx, lessThan(fileOffset));
      checkVisible(0);
      // 空尺寸盒只提供几何，命中由整行接收；先清空选择，防止断言沿用 Home 的结果。
      data.selectedKey = null;
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('label0'))));
      await tester.pump(kDoubleTapTimeout);
      expect(data.selectedKey, 0);
      await scroll.scrollTo(x: fileOffset, y: scroll.maxScrollExtent);
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('label5'))));
      await tester.pump();
      expect(data.selectedKey, 5);
    });
  }

  for (final replace in [false, true]) {
    testWidgets('End 首次测量深层尾行时接管旧横向动画，后续命令优先 replace=$replace', (tester) async {
      const labelKey = ValueKey('tail-label');
      var tail = _node('tail', builder: (_) => const SizedBox(key: labelKey, width: 40, height: 24));
      for (var i = 0; i < 5; i++) {
        tail = _node('branch-$i', children: [tail]);
      }
      final focus = FocusNode();
      final data = TreeController(
        items: [_node(0, width: 800), for (var i = 1; i < 100; i++) _node(i), tail],
        focusNode: focus,
      )..expandAll();
      addTearDown(focus.dispose);
      addTearDown(data.dispose);
      final updates = <double>[];
      await tester.pumpWidget(
        _host(
          NotificationListener<ScrollUpdateNotification>(
            onNotification: (event) {
              if (event.metrics.axis == .horizontal) updates.add(event.metrics.pixels);
              return false;
            },
            child: Tree(controller: data, builder: _content, style: const .new(indent: 96)),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      final scroll = data.scrollState!;
      final label = find.byKey(labelKey);
      expect(label, findsNothing);
      final old = scroll.scrollTo(x: 120, duration: const .new(seconds: 2));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      expect(scroll.offset2D.dx, inExclusiveRange(0, 120));
      updates.clear();

      await tester.sendKeyEvent(.end);
      if (replace) await scroll.scrollTo(x: 80);
      await tester.pump();
      expect(data.selectedKey, 'tail');
      final revealed = scroll.offset2D.dx;
      expect(revealed, replace ? equals(80) : greaterThan(240));
      expect(updates, [revealed]);
      final viewport = tester.getRect(find.byType(Tree));
      final rect = tester.getRect(label);
      if (replace) {
        expect(rect.left, greaterThan(viewport.right));
      } else {
        expect(rect.left, greaterThanOrEqualTo(viewport.left));
        expect(rect.right, lessThanOrEqualTo(viewport.right));
      }
      await tester.pump(const .new(seconds: 3));
      await tester.pumpAndSettle();
      await old;
      expect(scroll.offset2D.dx, revealed);
      expect(tester.getRect(label), rect);
      expect(updates, [revealed]);
    });
  }

  testWidgets('仅纵向拖动正文，横纵滚轮共用同一视口', (tester) async {
    final controller = TreeController(items: List.generate(100, (i) => _node(i, width: 700)));
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    final tree = find.byType(Tree);
    await tester.drag(tree, const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(controller.scrollState!.offset2D.dx, 0);
    await tester.sendEventToBinding(
      PointerScrollEvent(position: tester.getCenter(tree), scrollDelta: const .new(80, 0)),
    );
    await tester.pumpAndSettle();
    expect(controller.scrollState!.offset2D.dx, greaterThan(40));
    expect(controller.scrollState!.offset, 0);
    await tester.drag(tree, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(controller.scrollState!.offset, greaterThan(40));
    final before = controller.scrollState!.offset;
    await tester.sendEventToBinding(
      PointerScrollEvent(position: tester.getCenter(tree), scrollDelta: const Offset(0, 50)),
    );
    await tester.pumpAndSettle();
    expect(controller.scrollState!.offset, greaterThan(before));
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('长标签不折行，数据缩短后释放旧宽度', (tester) async {
    final controller = TreeController(
      items: [TreeItem(value: 'file', label: List.filled(30, 'directory/').join())],
    );
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, greaterThan(600));
    await controller.scrollState!.scrollTo(x: 300);
    await tester.pump();
    controller.items = [_node('file')];
    await tester.pump();
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    expect(controller.scrollState!.offset2D.dx, 0);
    expect(tester.getSize(_row('file')).height, 32);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('进入已展开节点时只定位到可用的直接子节点，不越过禁用分支选中孙节点或兄弟', (tester) async {
    final focus = FocusNode();
    final controller = TreeController(
      items: [
        TreeItem(
          value: 'root',
          label: '根',
          children: [
            TreeItem(value: 'off', label: '禁用', disabled: true, children: [_node('grandchild')]),
          ],
        ),
        _node('sibling'),
      ],
      selectedKey: 'root',
      expandedKeys: ['root', 'off'],
    )..focusNode = focus;
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await _pump(tester, controller);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.selectedKey, 'root');
    controller.collapse('off');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.selectedKey, 'root');
  });

  testWidgets('方向键展开与父子导航，End 揭示虚拟尾行且保留焦点', (tester) async {
    final controller = TreeController(
      items: [
        _node('root', children: [_node('leaf')]),
        ...List.generate(100, (i) => _node(i)),
      ],
      selectedKey: 'root',
    );
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    controller.focusNode = focus;
    await tester.pumpWidget(_host(Tree(builder: _content, controller: controller)));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.isExpanded('root'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.selectedKey, 'leaf');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(controller.selectedKey, 'root');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(controller.isExpanded('root'), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(controller.selectedKey, 99);
    expect(_row(99), findsOneWidget);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(controller.selectedKey, 'root');
    expect(controller.scrollState!.offset, 0);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('语义暴露选择和展开动作，热重载保留状态', (tester) async {
    final controller = TreeController(
      items: [
        _node('root', children: [_node('leaf')]),
      ],
    );
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    var semantics = tester.getSemantics(_row('root'));
    expect(semantics.getSemanticsData().hasAction(SemanticsAction.expand), isTrue);
    semantics.owner!.performAction(semantics.id, SemanticsAction.expand);
    await tester.pump();
    expect(_row('leaf'), findsOneWidget);
    semantics = tester.getSemantics(_row('leaf'));
    semantics.owner!.performAction(semantics.id, SemanticsAction.tap);
    await tester.pump();
    expect(controller.selectedKey, 'leaf');
    await reassembleSemantics(tester);
    expect(controller.selectedKey, 'leaf');
    expect(controller.isExpanded('root'), isTrue);
    semantics = tester.getSemantics(_row('root'));
    expect(semantics.getSemanticsData().hasAction(SemanticsAction.collapse), isTrue);
    semantics.owner!.performAction(semantics.id, SemanticsAction.collapse);
    await tester.pump();
    expect(_row('leaf'), findsNothing);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('替换控制器解绑旧监听，空数据可挂载并再次装入节点', (tester) async {
    final old = TreeController(items: [_node('old')]);
    final next = TreeController();
    addTearDown(old.dispose);
    addTearDown(next.dispose);
    await _pump(tester, old);
    await _pump(tester, next);
    old.items = [_node('ignored')];
    await tester.pump();
    expect(_row('old'), findsNothing);
    next.items = [_node('new')];
    await tester.pump();
    expect(_row('new'), findsOneWidget);
    expect(_row('ignored'), findsNothing);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('样式高度可以独立限定视口', (tester) async {
    final controller = TreeController(items: List.generate(30, (i) => _node(i)));
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: TestFrame(
          child: TestBox(
            width: 240,
            child: Column(
              mainAxisSize: .min,
              children: [
                Tree(
                  builder: _content,
                  controller: controller,
                  style: const TreeStyle(height: 128, tree: Style(fontSize: 14)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(controller.scrollState!.viewportDimension, 128);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('无需主题宿主即可显示焦点、选中和悬停反馈，显式样式整份替换', (tester) async {
    Color? contentColor;
    final controller = TreeController(
      items: [
        _node(
          'root',
          builder: (context) {
            contentColor = Div.of(context).textStyle.color;
            return const TestBox(width: 50, height: 16);
          },
          children: [_node('leaf')],
        ),
      ],
    );
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    final tree = find.byType(Tree);
    final root = tester.widget<Div>(find.descendant(of: tree, matching: find.byType(Div)).first);
    final row = tester.widget<Div>(_row('root'));
    expect(root.style?.bgColor, isNull);
    expect(root.style?.border, isNull);
    expect(root.style?.onFocusVisible?.outline?.outlineColor, const Color(0xff2861dd));
    expect(row.style?.bgColor, isNull);
    expect(row.style?.onHover?.bgColor, const Color(0xfff4f7fc));
    expect(row.style?.onSelected?.bgColor, const Color(0xffe8efff));

    const selected = Color(0xff123456);
    const hovered = Color(0xff654321);
    const style = TreeStyle(
      row: Style(
        onSelected: Style(color: selected),
        onHover: Style(color: hovered),
      ),
      expand: Style(color: Color(0xff345678)),
    );
    await tester.pumpWidget(_host(Tree(builder: _content, controller: controller, style: style)));
    final custom = tester.widget<Div>(_row('root')).style;
    expect(custom?.onSelected?.bgColor, isNull);
    expect(custom?.onHover?.bgColor, isNull);
    expect(custom?.borderRadius, isNull);
    controller.selectedKey = 'root';
    await tester.pump();
    expect(contentColor, selected);
    controller.selectedKey = null;
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_row('root')));
    await tester.pump();
    expect(contentColor, hovered);
    await mouse.removePointer();
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('高度未指定时按内容排版，空树不占高度', (tester) async {
    final controller = TreeController(items: [_node('a'), _node('b')]);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: TestFrame(
          child: TestBox(
            width: 240,
            child: Column(
              mainAxisSize: .min,
              children: [Tree(builder: _content, controller: controller)],
            ),
          ),
        ),
      ),
    );
    final tree = find.byType(Tree);
    expect(tester.getSize(tree).height, 64);
    expect(controller.scrollState!.maxScrollExtent, 0);
    controller.items = [];
    await tester.pump();
    expect(tester.getSize(tree).height, 0);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('控制器可更新焦点，RTL 方向键按父子关系导航', (tester) async {
    final firstFocus = FocusNode();
    final nextFocus = FocusNode();
    final controller = TreeController(
      items: [
        _node('root', children: [_node('leaf')]),
      ],
      selectedKey: 'root',
      focusNode: firstFocus,
    );
    addTearDown(controller.dispose);
    addTearDown(firstFocus.dispose);
    addTearDown(nextFocus.dispose);
    await tester.pumpWidget(
      _host(
        Directionality(
          textDirection: .rtl,
          child: Tree(builder: _content, controller: controller),
        ),
      ),
    );
    firstFocus.requestFocus();
    await tester.pump();
    controller.focusNode = nextFocus;
    await tester.pump();
    nextFocus.requestFocus();
    await tester.pump();
    expect(firstFocus.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(controller.isExpanded('root'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(controller.selectedKey, 'leaf');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.selectedKey, 'root');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.isExpanded('root'), isFalse);
    expect(nextFocus.hasPrimaryFocus, isTrue);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('截断预留受窗口约束，改变尺寸或还原样式后不会残留深层宽度', (tester) async {
    final data = TreeController(
      items: [
        _node('dir', children: [_node('file', width: 480)]),
      ],
    )..expandAll();
    addTearDown(data.dispose);
    const style = TreeStyle(indent: 240, row: Style(textOverflow: .ellipsis));
    Future<void> resize(double width, double reserve, double extent) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: TestFrame(
            child: TestBox(
              width: width,
              height: 96,
              child: Tree(
                controller: data,
                style: style.copyWith(labelReserve: reserve),
                builder: _content,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(data.scrollState!.dimensionsOf(.horizontal)!.max, extent);
      expect(data.scrollState!.offset2D.dx, lessThanOrEqualTo(extent));
    }

    // 叶子前缀固定 240 + 8 + 12 + 24。窄窗限半宽，宽窗不必滚动。
    await resize(300, 160, 134);
    await data.scrollState!.scrollTo(x: 134);
    await resize(200, 160, 184);
    await resize(200, 48, 132);
    await resize(480, 160, 0);
    await resize(300, 160, 134);
    expect(tester.takeException(), isNull);
  });

  testWidgets('行样式声明省略时标签截断在视口内，前缀放不下才产生横向范围', (tester) async {
    final controller = TreeController(
      items: [
        TreeItem(value: 'file', label: List.filled(30, 'directory/').join()),
        _node(
          'a',
          children: [
            _node('b', children: [_node('c', width: 80)]),
          ],
        ),
      ],
    );
    addTearDown(controller.dispose);
    Widget tree(double indent) => _host(
      Tree(
        builder: _content,
        controller: controller,
        style: TreeStyle(
          indent: indent,
          row: const Style(textOverflow: .ellipsis),
        ),
      ),
    );
    await tester.pumpWidget(tree(24));
    final viewport = tester.getRect(find.byType(Tree));
    final label = find.descendant(of: _row('file'), matching: find.byType(Div)).last;
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    expect(tester.getRect(label).right, lessThanOrEqualTo(viewport.right - 12 + 0.01));
    expect(tester.getRect(label).width, greaterThan(150));

    // 用固定的 80 宽内容消除系统字体和 Ahem 的字宽差异。
    // 第三层前缀为 8 + 12 + 2 × 100 + 24，再保留 48 的标签，超出 240 的部分可以横向滚动露出。
    controller.expandAll();
    await tester.pumpWidget(tree(100));
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, closeTo(52, 0.01));
    expect(tester.getRect(label).right, lessThanOrEqualTo(viewport.right - 12 + 52 + 0.01));
    controller.collapse('a');
    await tester.pump();
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('只改颜色的样式保留滚出视口的宽度，改缩进时重新测量', (tester) async {
    final controller = TreeController(items: List.generate(100, (i) => _node(i, width: i == 0 ? 800 : 50)));
    addTearDown(controller.dispose);
    Widget tree(TreeStyle style) => _host(Tree(builder: _content, controller: controller, style: style));
    await tester.pumpWidget(tree(const TreeStyle()));
    final wide = controller.scrollState!.dimensionsOf(.horizontal)!.max;
    expect(wide, greaterThan(600));
    await controller.scrollState!.scrollToEnd();
    await controller.scrollState!.scrollTo(x: 300);
    await tester.pump();
    expect(_row(0), findsNothing);

    const tinted = Style(
      color: Color(0xff123456),
      onSelected: Style(bgColor: Color(0xff654321)),
    );
    await tester.pumpWidget(tree(const TreeStyle(row: tinted)));
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, wide);
    expect(controller.scrollState!.offset2D.dx, 300);

    await tester.pumpWidget(tree(const TreeStyle(indent: 12, row: tinted)));
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    expect(controller.scrollState!.offset2D.dx, 0);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('展开箭头转向过渡，尺寸跟随 expand 的 iconSize，收起也有过渡', (tester) async {
    final controller = TreeController(
      items: [
        _node('root', children: [_node('leaf')]),
      ],
    );
    addTearDown(controller.dispose);
    Widget tree({bool reduced = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: _host(
        Tree(
          builder: _content,
          controller: controller,
          expandIcon: const Icon(IconData(0xe001)),
          style: const TreeStyle(expand: Style(iconSize: 16)),
        ),
      ),
    );
    await tester.pumpWidget(tree());
    final arrow = find.descendant(of: _row('root'), matching: find.byType(Icon));
    // 读取最终绘制的箭头方向，包含祖先上的变换和动画中间值。
    double turns() {
      final box = tester.renderObject<RenderBox>(arrow);
      final axis = box.localToGlobal(const Offset(1, 0)) - box.localToGlobal(Offset.zero);
      return axis.direction / (2 * math.pi);
    }

    expect(tester.getSize(arrow), const Size(16, 16));
    expect(turns(), 0);

    controller.expand('root');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(turns(), allOf(greaterThan(0), lessThan(.25)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(turns(), closeTo(.25, 1e-6));

    await tester.pumpWidget(tree(reduced: true));
    controller.collapse('root');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(turns(), inExclusiveRange(0, .25));
    await tester.pump(const Duration(milliseconds: 100));
    expect(turns(), 0);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('树节点省略 children 时为叶子，前缀、选择通知和节点激活正常响应', (tester) async {
    final calls = <String>[];
    const icon = IconData(0x25b6);
    final controller = TreeController(
      items: [
        TreeItem(
          value: 'plain',
          label: 'plain',
          leading: const TestBox(key: ValueKey('prefix'), width: 16, height: 16),
        ),
        const TreeItem(value: 'icon', label: 'icon', leading: icon),
        const TreeItem(value: 'last', label: 'last'),
      ],
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      event: TreeEvent(
        onSelected: (node) => calls.add('select ${node.value}'),
        onNodeTap: (node) => calls.add('tap ${node.value}'),
      ),
    );
    expect(controller.items.first.children, isEmpty);
    expect(find.byKey(const ValueKey('prefix')), findsOneWidget);
    expect(tester.widget<Icon>(find.byType(Icon)).child, icon);
    await tester.tapAt(tester.getCenter(_row('plain')));
    await tester.pump();
    expect(controller.selectedKey, 'plain');
    expect(calls, ['select plain', 'tap plain']);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, ['select plain', 'tap plain', 'tap plain']);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    expect(controller.selectedKey, 'icon');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    expect(controller.selectedKey, 'last');
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('替换树的 builder 后清理离屏行宽度并修正横向位置', (tester) async {
    final controller = TreeController(
      items: List.generate(100, (i) => TreeItem(value: i, label: '$i')),
    );
    addTearDown(controller.dispose);
    Widget tree(double firstWidth) => _host(
      Tree(
        controller: controller,
        builder: (_, node) => TestBox(width: node.value == 0 ? firstWidth : 50),
      ),
    );
    await tester.pumpWidget(tree(800));
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, greaterThan(600));
    await controller.scrollState!.scrollToEnd();
    await controller.scrollState!.scrollTo(x: 300);
    await tester.pump();
    expect(_row(0), findsNothing);
    await tester.pumpWidget(tree(50));
    await tester.pump();
    await tester.pump();
    expect(controller.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    expect(controller.scrollState!.offset2D.dx, 0);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('整树投影复用时只重建新旧选中行，回调读到更新后的状态', (tester) async {
    final calls = <Object?>[];
    final builds = <Object>[];
    final controller = TreeController(
      items: List.generate(
        5000,
        (i) => _node(
          i,
          builder: (_) {
            builds.add(i);
            return const SizedBox.square(dimension: 20);
          },
        ),
      ),
    );
    addTearDown(controller.dispose);
    await _pump(tester, controller, event: TreeEvent(onSelected: (_) => calls.add(controller.selectedKey)));
    final before = controller.visibleNodes;
    builds.clear();
    controller.selectedKey = 1;
    await tester.pump();
    expect(calls, isEmpty);
    expect(builds, [1]);
    builds.clear();
    await tester.tap(_row(2));
    await tester.pump();
    expect(calls, [2]);
    expect(builds, unorderedEquals([1, 2]));
    expect(identical(before, controller.visibleNodes), isTrue);
    builds.clear();
    controller.selectedKey = 4999;
    await tester.pump();
    expect(builds, [2]);
    await controller.scrollState!.scrollToEnd();
    await tester.pump();
    expect(tester.widget<Div>(_row(4999)).semantics!.properties.selected, isTrue);
  });

  testWidgets('默认折线使用内联矢量，箭头即时响应且不选择；同层叶子和文件夹标题对齐', (tester) async {
    final controller = TreeController(
      items: const [
        TreeItem(
          value: 'folder',
          label: 'Folder',
          leading: IconData(0xe001),
          children: [TreeItem(value: 'child', label: 'Child')],
        ),
        TreeItem(value: 'file', label: 'File'),
      ],
    );
    addTearDown(controller.dispose);
    final changes = <bool>[];
    final tree = Tree(
      controller: controller,
      style: const TreeStyle(tree: Style(iconSize: 20)),
      expandOnTap: true,
      event: TreeEvent(onExpansionChanged: (_, open) => changes.add(open)),
    );
    for (final rtl in [false, true]) {
      await tester.pumpWidget(_host(Directionality(textDirection: rtl ? .rtl : .ltr, child: tree)));
      final arrow = find.byWidgetPredicate((w) => w is Icon && w.svgSource != null && w.matchTextDirection);
      expect(arrow, findsOneWidget);
      double edge(String label) {
        final rect = tester.getRect(find.byWidgetPredicate((w) => w is Div && w.child == label));
        return rtl ? rect.right : rect.left;
      }

      expect(edge('Folder'), closeTo(edge('File'), .01));
      changes.clear();
      await tester.tap(arrow);
      expect(changes, [true]);
      await tester.pump();
      expect(_row('child'), findsOneWidget);
      await tester.tap(arrow);
      expect(changes, [true, false]);
      await tester.pumpAndSettle();
      expect(_row('child'), findsNothing);
      expect(controller.selectedKey, isNull);
    }
  });

  testWidgets('叶子固定占位不挂载额外 Div，切换方向和带外边距的展开样式仍与分支对齐', (tester) async {
    final controller = TreeController(
      items: [
        _node('dir', children: [_node('child')]),
        _node('file'),
      ],
    );
    addTearDown(controller.dispose);
    for (final rtl in [false, true]) {
      for (final custom in [false, true]) {
        final style = TreeStyle(
          expand: custom
              ? const Style(width: 30, margin: EdgeInsetsDirectional.only(start: 2, end: 5))
              : const Style(width: 37, height: 24),
        );
        await tester.pumpWidget(
          _host(
            Directionality(
              textDirection: rtl ? .rtl : .ltr,
              child: Tree(controller: controller, style: style),
            ),
          ),
        );
        for (final id in ['dir', 'file']) {
          final row = tester.getRect(_row(id));
          final label = tester.getRect(find.byWidgetPredicate((w) => w is Div && w.child == 'node $id'));
          expect(rtl ? row.right - label.right : label.left - row.left, 8 + 37);
        }
        if (!custom) {
          expect(
            find.descendant(of: _row('file'), matching: find.byType(Div)),
            findsOneWidget,
            reason: '默认叶子内部只需要内容本身',
          );
        }
      }
    }
  });

  testWidgets('自定义节点操作保留独立读屏动作，默认文字由行语义读一次', (tester) async {
    var calls = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final controller = TreeController(items: [_node('editor'), _node('plain')]);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Tree(
          controller: controller,
          builder: (_, node) => node.value == 'editor'
              ? Div(
                  key: const Key('action'),
                  focusNode: focus,
                  semantics: Semantics(container: true, label: '编辑文件', button: true, onTap: () => calls++),
                  style: const Style(width: 48, height: 24),
                )
              : null,
        ),
      ),
    );
    final semantics = tester.getSemantics(find.byKey(const Key('action')));
    expect(semantics.getSemanticsData().label, '编辑文件');
    semantics.owner!.performAction(semantics.id, SemanticsAction.tap);
    await tester.pump();
    expect(calls, 1);
    expect(controller.selectedKey, isNull);
    expect(tester.getSemantics(_row('plain')).getSemanticsData().label, 'node plain');
    expect(focus.canRequestFocus, isTrue);
    controller.items = const [TreeItem(value: 'editor', label: 'Editor', disabled: true)];
    await tester.pump();
    final disabled = tester.getSemantics(find.byKey(const Key('action'))).getSemanticsData();
    expect(disabled.label, '编辑文件');
    expect(disabled.hasAction(SemanticsAction.tap), isFalse);
    expect(focus.canRequestFocus, isFalse);
  });
}
