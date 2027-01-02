import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../cores/div/support/el_test_app.dart';

/// 用真实散列和比较次数检测回退到逐项查找，不依赖测试机器帧耗时。
class _Probe {
  _Probe(this.id, this.onLookup);

  final int id;
  final VoidCallback onLookup;

  @override
  int get hashCode {
    onLookup();
    return id;
  }

  @override
  bool operator ==(Object other) {
    onLookup();
    return other is _Probe && id == other.id;
  }
}

class _DenseSelect extends Select<int> {
  const _DenseSelect({
    super.key,
    required super.options,
    super.value,
    super.modelValue,
    super.onChanged,
    super.panelStyle,
  });
  @override
  SelectState<int> createState() => _DenseSelectState();
}

class _DenseSelectState extends SelectState<int> {
  @override
  PopupTransition get transition => const .slide(distance: 0);

  @override
  EdgeInsetsGeometry? selectedItemInsets(BuildContext context) => widget.panelStyle?.padding;

  @override
  Object? selectedMark(BuildContext context) => null;
  @override
  double resolveOptionExtent(BuildContext context) => 32;

  @override
  double get menuMaxHeight => 96;
}

void main() {
  const options = [
    SelectOption(value: 'a', label: 'Alpha'),
    SelectOption(value: 'b', label: 'Beta', disabled: true),
    SelectOption(value: 'c', label: 'Gamma'),
  ];
  Finder option(String value) => find.byKey(ValueKey(value));
  Widget host(Widget child) => ElTestApp(
    home: Center(child: SizedBox(width: 240, child: child)),
  );

  testWidgets('品牌可以压缩候选且不保留标记空列，虚拟列表与键盘共用实际行高', (t) async {
    final key = GlobalKey<SelectState<int>>();
    final changes = <int?>[];
    await t.pumpWidget(
      host(
        _DenseSelect(
          key: key,
          value: 0,
          options: [for (int i = 0; i < 80; ++i) SelectOption(value: i, label: 'Row $i')],
          onChanged: changes.add,
        ),
      ),
    );
    key.currentState!.open();
    await t.pumpAndSettle();
    final first = find.byKey(const ValueKey(0));
    final caption = find.descendant(of: first, matching: find.byWidgetPredicate((w) => w is Div && w.child == 'Row 0'));
    expect(t.getSize(first).height, 32);
    expect(t.getTopLeft(caption).dx, t.getTopLeft(first).dx);
    expect(find.byKey(const ValueKey(79)), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.end);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey(79)).hitTestable(), findsOne);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(changes, [79]);
  });

  testWidgets('原位展开按业务值定位虚拟列表，非对称留白与禁用选项不造成首帧跳动', (t) async {
    final key = GlobalKey<SelectState<int>>();
    final options = [for (var i = 0; i < 10000; i++) SelectOption(value: i, label: 'Row $i', disabled: i == 7315)];
    await t.pumpWidget(
      host(
        _DenseSelect(
          key: key,
          options: options,
          value: 7315,
          panelStyle: const .new(padding: .only(top: 3, bottom: 7)),
        ),
      ),
    );
    final target = t.getCenter(find.byKey(key));
    final selected = find.byKey(const ValueKey(7315));
    key.currentState!.open();
    await t.pump();
    expect(t.getCenter(selected), target);
    expect(find.byKey(const ValueKey(0)), findsNothing);
    final scroll = Scroll.of(t.element(selected));
    expect(scroll.widget.keepOffset, isFalse);
    expect(scroll.widget.initialPixels, scroll.offset);
    expect(scroll.viewportDimension, 86);
    await t.pumpAndSettle();
    expect(t.getCenter(selected), target);
    final popup = Popup.of(t.element(selected));
    final panel = popup.geometry!.panelRect;
    expect(panel.height, 96);
    await t.sendKeyEvent(.end);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey(9999)).hitTestable(), findsOne);
    expect(selected, findsNothing);
    expect(popup.geometry!.panelRect, panel);
  });

  testWidgets('退场中换值重开，第一帧按新业务值对齐且不丢触发器焦点', (t) async {
    final key = GlobalKey<SelectState<int>>();
    final model = ValueNotifier<int?>(60);
    addTearDown(model.dispose);
    await t.pumpWidget(
      host(
        _DenseSelect(
          key: key,
          modelValue: model,
          options: [for (var i = 0; i < 400; i++) .new(value: i, disabled: i == 320)],
          panelStyle: const .new(padding: .only(top: 3, bottom: 7)),
        ),
      ),
    );
    final state = key.currentState!;
    final target = t.getCenter(find.byKey(key));
    final first = find.byKey(const ValueKey(60)), next = find.byKey(const ValueKey(320));
    state.open();
    await t.pumpAndSettle();
    expect(t.getCenter(first), target);
    final popup = Popup.of(t.element(first));
    state.close();
    model.value = 320;
    await t.pump(const .new(milliseconds: 16));
    expect(popup.animation, isNotNull);
    state.open();
    await t.pump();
    expect(t.getCenter(next), target);
    expect(first, findsNothing);
    expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
    await t.pumpAndSettle();
    expect(t.getCenter(next), target);
    expect(state.value, 320);
  });

  testWidgets('多选搜索首帧按实际窗口显露可用项，空查询恢复时不重建输入焦点', (t) async {
    final key = GlobalKey<SelectState<int>>();
    await t.pumpWidget(
      host(
        Select<int>.multi(
          key: key,
          options: [for (var i = 0; i < 500; i++) .new(value: i, label: 'Row $i', disabled: i == 20)],
          values: const [477, 20, 411],
          searchable: true,
          emptyText: '无匹配项',
          panelStyle: const .new(maxHeight: 132, padding: .only(top: 3, bottom: 7)),
        ),
      ),
    );
    final state = key.currentState!;
    final input = state.searchInputKey.currentState;
    final row = find.byKey(const ValueKey(411));
    void expectActive() {
      expect(state.activeOption?.value, 411);
      expect(row.hitTestable(), findsOneWidget);
      expect(find.byKey(const ValueKey(0)), findsNothing);
      final scroll = Scroll.of(t.element(row));
      expect(scroll.viewportDimension, 122);
      expect(scroll.offset, 412 * 48 - 122);
      expect(t.getBottomRight(row).dy, t.getBottomRight(find.byKey(scroll.widget.key!)).dy);
      expect(state.searchInputKey.currentState, same(input));
      expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
    }

    state.open();
    await t.pump();
    expectActive();
    state.setQuery('没有这项');
    await t.pump();
    expect(state.activeOption, isNull);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '无匹配项'), findsOneWidget);
    state.setQuery('');
    await t.pump();
    expectActive();
    expect(state.values, [477, 20, 411]);
  });

  testWidgets('键盘挤压与行高变化后显露当前高亮，不吸回已选值', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(800, 600);
    addTearDown(t.view.reset);
    final key = GlobalKey<SelectState<int>>();
    final items = [for (var i = 0; i < 100; i++) SelectOption(value: i)];
    Widget page(double extent) => ElTestApp(
      home: Column(
        children: [
          const SizedBox(height: 52),
          SizedBox(
            width: 240,
            child: Select(
              key: key,
              options: items,
              value: 3,
              optionStyle: .new(minHeight: extent),
              panelStyle: const .new(maxHeight: 220),
            ),
          ),
        ],
      ),
    );
    await t.pumpWidget(page(48));
    final state = key.currentState!;
    state.open();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.end);
    await t.pumpAndSettle();
    await t.sendKeyEvent(.arrowUp);
    await t.pumpAndSettle();
    final row = find.byKey(const ValueKey(98));
    final scroll = Scroll.of(t.element(row));
    final original = scroll.viewportDimension;
    void expectVisible() {
      final window = t.getRect(find.byKey(scroll.widget.key!));
      expect(t.getRect(row).top, greaterThanOrEqualTo(window.top));
      expect(t.getRect(row).bottom, lessThanOrEqualTo(window.bottom));
      expect(row.hitTestable(), findsOneWidget);
      expect(state.activeOption?.value, 98);
      expect(state.value, 3);
      expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
    }

    t.view.viewInsets = const FakeViewPadding(bottom: 360);
    await t.pumpAndSettle();
    expect(scroll.viewportDimension, lessThan(original));
    expectVisible();
    await t.pumpWidget(page(72));
    await t.pumpAndSettle();
    expect(t.getSize(row).height, 72);
    expectVisible();
  });

  testWidgets('面板不足一行时高亮文字稳定居中；增高后显露整行，收窄后仍可点击', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final changes = <String?>[];
    Widget page(double height) => host(
      Select(
        key: key,
        options: options,
        optionStyle: const .new(minHeight: 72),
        panelStyle: .new(maxHeight: height),
        onChanged: changes.add,
      ),
    );
    await tester.pumpWidget(page(40));
    key.currentState!.open();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump(); // 等键盘定位写入滚动偏移，下一帧才挂载末行。
    expect(key.currentState!.activeOption?.value, 'c');
    final row = option('c');
    final viewport = find.ancestor(of: row, matching: find.byType(Scroll)).first;
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getCenter(row).dy, closeTo(tester.getCenter(viewport).dy, .01));
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(page(132));
    await tester.pumpAndSettle();
    final rect = tester.getRect(viewport);
    expect(tester.getTopLeft(row).dy, greaterThanOrEqualTo(rect.top));
    expect(tester.getBottomRight(row).dy, lessThanOrEqualTo(rect.bottom));
    await tester.pumpWidget(page(32));
    await tester.pumpAndSettle();
    expect(row.hitTestable(), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('拖动与滚轮不吸回高亮，键盘可重新定位；候选异步换序保留活动项', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    final items = [for (var i = 1; i <= 40; i++) SelectOption(value: i, label: '地点 $i')];
    Widget page(List<SelectOption<int>> rows) =>
        host(Select(key: key, options: rows, panelStyle: const .new(maxHeight: 180)));
    await tester.pumpWidget(page(items));
    key.currentState!.open();
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey(1)), last = find.byKey(const ValueKey(40));
    final viewport = find.ancestor(of: first, matching: find.byType(Scroll)).first;
    final point = tester.getCenter(viewport);
    final position = Scroll.of(tester.element(first));
    await tester.timedDragFrom(point, const Offset(0, -85), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final dragged = position.offset;
    expect(dragged, greaterThan(40));
    await tester.sendEventToBinding(PointerScrollEvent(position: point, scrollDelta: const Offset(0, 100)));
    await tester.pumpAndSettle();
    expect(position.offset, greaterThan(dragged));
    expect(key.currentState!.activeOption?.value, 1);
    final wheeled = position.offset;
    await tester.pumpWidget(page(items));
    await tester.pumpAndSettle();
    expect(position.offset, wheeled);
    expect(first.hitTestable(), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.byKey(const ValueKey(39))));
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption?.value, 39);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption?.value, 40);
    await mouse.removePointer();
    await tester.pumpWidget(page(items.reversed.toList()));
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption?.value, 40);
    expect(last.hitTestable(), findsOneWidget);
    expect(Scroll.of(tester.element(last)), same(position));
    expect(position.offset, 0);
    await tester.pumpWidget(page(items.sublist(38)));
    await tester.pumpAndSettle();
    expect(position.offset, 0);
    expect(key.currentState!.activeOption?.value, 40);
    expect(find.byKey(const ValueKey(39)).hitTestable(), findsOneWidget);
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 40);
  });

  testWidgets('空查询复开万项末尾及父级重建沿用索引，禁用项和多选仍按列表次序定位', (tester) async {
    var lookups = 0;
    final items = List.generate(
      10000,
      (i) => SelectOption(value: _Probe(i, () => lookups++), label: '项目 $i', disabled: i == 20),
    );
    final key = GlobalKey<SelectState<_Probe>>();
    Widget single() => host(Select(key: key, options: items, value: items.last.value));
    await tester.pumpWidget(single());
    await tester.pumpAndSettle();
    lookups = 0;
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.pumpWidget(single());
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption, same(items.last));
    expect(find.byKey(ValueKey(items.last.value)), findsOneWidget);
    expect(lookups, lessThan(500), reason: '重新定位只应访问高亮值及视窗附近的行');
    key.currentState!.close();
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      host(Select.multi(key: key, options: items, values: [items.last.value, items[20].value, items[90].value])),
    );
    await tester.pumpAndSettle();
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption, same(items[90]));
  });

  testWidgets('非空查询复用默认过滤，分组上限和捕获外部变量的过滤器仍取最新配置', (t) async {
    final key = GlobalKey<SelectState<String>>();
    var match = 'c';
    bool filter(SelectOption<String> option, String query) => option.value == match;
    Widget page({bool custom = false, int max = 2}) => host(
      Select<String>.multi(
        key: key,
        options: options,
        values: const ['a'],
        searchable: true,
        max: max,
        filter: custom ? filter : null,
      ),
    );
    await t.pumpWidget(page());
    final state = key.currentState!;
    state.setQuery('a');
    await t.pumpAndSettle();
    await t.sendKeyEvent(.arrowDown);
    await t.pumpAndSettle();
    final filtered = state.visibleOptions;
    expect(state.activeOption, same(options.last));
    await t.pumpWidget(page());
    expect(state.visibleOptions, same(filtered));
    expect(state.activeOption, same(options.last));
    await t.pumpWidget(page(max: 1));
    expect(state.visibleOptions, same(filtered));
    expect(state.activeOption, same(options.first));

    await t.pumpWidget(page(custom: true));
    expect(state.visibleOptions.single, same(options.last));
    match = 'a';
    await t.pumpWidget(page(custom: true));
    expect(state.visibleOptions.single, same(options.first));
    await t.pumpWidget(page());
    expect(state.visibleOptions, options);
    expect(state.values, ['a']);
  });

  testWidgets('检索换代后旧候选不能提交，关闭搜索模式时不留下隐藏过滤', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final changes = <String?>[];
    Widget page(bool search) =>
        host(Select<String>(key: key, options: options, searchable: search, onChanged: changes.add));
    await tester.pumpWidget(page(true));
    final state = key.currentState!..open();
    await tester.pumpAndSettle();
    final previous = tester.widget<Div>(option('a')).semantics!.properties.onTap!;
    state.setQuery('Gam');
    previous();
    expect(changes, isEmpty);
    expect(state.isOpen, isTrue);
    await tester.pumpAndSettle();
    expect(state.activeOption, same(options.last));

    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    expect(state.query, isEmpty);
    expect(state.visibleOptions, options);
    state.open();
    await tester.pumpAndSettle();
    await tester.tap(option('a'));
    await tester.pumpAndSettle();
    expect(changes, ['a']);
  });

  testWidgets('受控多选保留不可变快照，拒绝请求不改摘要，切到模型后同帧连续改选即时生效', (t) async {
    final key = GlobalKey<SelectState<String>>();
    final initial = ['a'];
    final requests = <List<String>>[];
    Widget page() => host(Select.multi(key: key, options: options, values: initial, onValuesChanged: requests.add));
    await t.pumpWidget(page());
    final state = key.currentState!;
    final first = state.values;
    expect(() => first.clear(), throwsUnsupportedError);
    initial[0] = 'c';
    await t.pumpWidget(page());
    expect(first, ['a']);
    expect(state.displayText, 'Gamma');
    expect(state.activeOption, same(options.last));
    state.open();
    await t.pumpAndSettle();
    state.choose('a');
    await t.pump();
    expect(requests.single, ['c', 'a']);
    expect(state.displayText, 'Gamma');
    final model = ValueNotifier(initial);
    addTearDown(model.dispose);
    await t.pumpWidget(host(Select.multi(key: key, options: options, modelValues: model)));
    await t.pumpAndSettle();
    state.choose('a');
    expect(state.displayText, 'Gamma, Alpha');
    expect(state.selectedOptions, [options.first, options.last]);
    state.choose('c');
    expect(state.values, ['a']);
    expect(state.displayText, 'Alpha');
    expect(initial, ['c']);
    await t.pumpAndSettle();
    expect(t.widget<Div>(option('a')).selected, isTrue);
    expect(t.widget<Div>(option('c')).selected, isFalse);
  });

  testWidgets('单选提交一次，触发器再次点击只关闭；清除不重开，外部模型仍按基础契约通知', (tester) async {
    final model = ValueNotifier<String?>('a');
    final key = GlobalKey<SelectState<String>>();
    final changes = <String?>[];
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(Select(key: key, options: options, modelValue: model, onChanged: changes.add, clearable: true)),
    );
    await tester.tap(find.byType(Select<String>));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, true);
    await tester.tap(find.byType(Select<String>));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, false);
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(option('c'));
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    expect(model.value, 'c');
    expect(key.currentState!.triggerFocusNode.hasPrimaryFocus, true);
    await tester.tap(find.byKey(ValueKey('select-clear')));
    await tester.pumpAndSettle();
    expect(changes, ['c', null]);
    expect(key.currentState!.isOpen, false);
    model.value = 'a';
    await tester.pumpAndSettle();
    expect(changes, ['c', null, 'a']);
    expect(key.currentState!.displayText, 'Alpha');
  });

  testWidgets('默认下拉标记跟随开合，显式空样式不附带默认标记', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    Finder mark(Object icon) => find.byWidgetPredicate((w) => w is Div && w.child == icon);
    await tester.pumpWidget(host(Select(key: key, options: options)));
    expect(mark(PlatformIcons.current.sortDescending), findsOneWidget);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(mark(PlatformIcons.current.sortAscending), findsOneWidget);
    key.currentState!.close();
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(Select(key: key, options: options, style: const .new())));
    expect(mark(PlatformIcons.current.sortDescending), findsNothing);
  });

  testWidgets('搜索只绘制外框，默认候选区分键盘高亮、选中和禁用', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    await tester.pumpWidget(host(Select(key: key, options: options, searchable: true, value: 'a')));
    final boxes = find.descendant(of: find.byKey(key), matching: find.byType(Div));
    expect(tester.widgetList<Div>(boxes).where((w) => w.style?.border != null), hasLength(1));
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(option('a')).style?.onSelected?.color, isNotNull);
    expect(tester.widget<Div>(option('b')).style?.onDisabled, isNotNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(option('a')).style?.bgColor, isNull);
    expect(tester.widget<Div>(option('c')).style?.bgColor, isNotNull);
  });

  testWidgets('基础选择器使用平台图标与局部读屏名，显式样式不叠加默认外观', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final icons = Components.instance.icons;
    Finder icon(Object data) => find.byWidgetPredicate((w) => w is Div && w.child == data);
    await tester.pumpWidget(
      host(
        Select(
          key: key,
          value: 'a',
          options: options,
          clearable: true,
          clearLabel: '清空目的地',
          panelStyle: const .new(padding: .all(4)),
          optionStyle: const .new(fontSize: 15),
        ),
      ),
    );
    expect(icon(icons.sortDescending), findsOneWidget);
    expect(tester.widget<Div>(icon(icons.close)).semantics!.properties.label, '清空目的地');
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(icon(icons.sortAscending), findsOneWidget);
    expect(icon(icons.check), findsOneWidget);
    final style = tester.widget<Div>(option('a')).style!;
    expect(style.fontSize, 15);
    expect(style.bgColor, isNull);
    expect(style.onSelected, isNull);
    expect(style.onTap, isNull);
    expect(style.onHover, isNull);
  });

  testWidgets('异步载入标签同步已关闭的搜索框，打开时保留查询，关闭后显示新标签', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    final queries = <String>[];
    Widget scene(String? label) => host(
      Select<int>(
        key: key,
        value: 1,
        searchable: true,
        options: [if (label != null) SelectOption(value: 1, label: label)],
        onQueryChanged: queries.add,
      ),
    );
    await tester.pumpWidget(scene(null));
    await tester.pumpAndSettle();
    final state = key.currentState!;
    final input = state.searchInputKey.currentState!;
    expect(input.text, '1');
    await tester.pumpWidget(scene('上海'));
    await tester.pumpAndSettle();
    expect(input.text, '上海');
    expect(state.isOpen, isFalse);
    expect(queries, isEmpty);

    state.setQuery('上');
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene('上海市'));
    await tester.pumpAndSettle();
    expect(input.text, '上');
    expect(state.visibleOptions.single.text, '上海市');
    state.close();
    await tester.pumpAndSettle();
    expect(input.text, '上海市');
    expect(queries, ['上']);
  });

  testWidgets('搜索不提交业务值，组字按键不选项，键盘候选与点击保留输入法焦点', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final changes = <String?>[];
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(Select(key: key, options: options, modelValue: model, searchable: true, onChanged: changes.add)),
    );
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    final state = key.currentState!;
    final input = state.searchInputKey.currentState!;
    input.selectAll();
    input.insertText('Ga');
    await tester.pumpAndSettle();
    expect(state.visibleOptions.map((o) => o.value), ['c']);
    expect(state.value, 'a');
    expect(changes, isEmpty);
    input.debugBuffer.applyInput(0, input.text.length, '你', composing: TextRange(start: 0, end: 1));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(state.value, 'a');
    expect(input.isComposing, true);
    input.debugBuffer.finishImeComposition();
    await tester.pumpAndSettle();
    expect(state.visibleOptions, isEmpty);
    input.selectAll();
    input.insertText('Ga');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    expect(state.isOpen, false);
    expect(input.text, 'Gamma');
    expect(state.triggerFocusNode.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
    state.open();
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(state.isOpen, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(state.isOpen, false);
  });

  testWidgets('多选数量限制与表单复用，禁用不提交，重置和清除不修改初值列表', (tester) async {
    final form = GlobalKey<FormState>();
    final key = GlobalKey<SelectState<String>>();
    final initial = <String>['a'];
    final data = <String, dynamic>{'choices': initial};
    var changes = 0;
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          child: FormItem(
            prop: 'choices',
            child: Select<String>.multi(
              key: key,
              min: 1,
              max: 2,
              clearable: true,
              options: [
                for (final value in ['a', 'b', 'c']) SelectOption(value: value),
              ],
              onValuesChanged: (_) => changes++,
            ),
          ),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(option('a')).disabled, true);
    await tester.tap(option('b'));
    await tester.pumpAndSettle();
    expect(data['choices'], ['a', 'b']);
    expect(changes, 1);
    expect(key.currentState!.isOpen, true);
    expect(tester.widget<Div>(option('c')).disabled, true);
    key.currentState!.choose('c');
    expect(changes, 1);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(data['choices'], ['a']);
    expect(initial, ['a']);
    key.currentState!.clear();
    await tester.pumpAndSettle();
    expect(data['choices'], isEmpty);
    expect(changes, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('带初值检索使用独立草稿，关闭恢复全量快照，保留焦点时下一次键入不拼接已选标签', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final queries = <String>[];
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(Select(key: key, options: options, modelValue: model, searchable: true, onQueryChanged: queries.add)),
    );
    final state = key.currentState!;
    final all = state.visibleOptions;
    final input = state.searchInputKey.currentState!;
    expect(input.text, 'Alpha');
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    expect(input.text, isEmpty);
    input.insertText('Ga');
    await tester.pumpAndSettle();
    expect(state.query, 'Ga');
    expect(state.visibleOptions.single.value, 'c');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(state.value, 'c');
    expect(state.query, isEmpty);
    expect(state.visibleOptions, same(all));
    expect(input.text, 'Gamma');
    expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
    input.insertText('Al');
    await tester.pumpAndSettle();
    expect(state.isOpen, isTrue);
    expect(state.query, 'Al');
    expect(state.visibleOptions.single.value, 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(state.query, isEmpty);
    expect(state.visibleOptions, same(all));
    expect(input.text, 'Gamma');
    expect(queries, ['Ga', 'Al']);
  });

  testWidgets('输入法组字未结束时，关闭、重新打开和绑定值变化都不覆盖候选或误提交', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    final queries = <String>[];
    await tester.pumpWidget(
      host(Select(key: key, options: options, modelValue: model, searchable: true, onQueryChanged: queries.add)),
    );
    final state = key.currentState!;
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    final input = state.searchInputKey.currentState!;
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Ga',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump();
    expect(input.isComposing, isTrue);
    state.close();
    await tester.pumpAndSettle();
    model.value = 'c';
    await tester.pumpAndSettle();
    expect(input.isComposing, isTrue);
    expect(input.text, 'Ga');
    state.open();
    await tester.pumpAndSettle();
    expect(input.isComposing, isTrue);
    expect(input.text, 'Ga');
    expect(queries, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(input.isComposing, isTrue);
    expect(state.isOpen, isTrue);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(text: 'Gam', selection: TextSelection.collapsed(offset: 3)),
    );
    await tester.pumpAndSettle();
    expect(input.isComposing, isFalse);
    expect(queries, ['Gam']);
    expect(state.visibleOptions.single.value, 'c');
    expect(model.value, 'c');
    expect(tester.testTextInput.hasAnyClients, isTrue);
  });

  testWidgets('组字中主动清空或点选只提交业务值，单选回填、多选保留输入且可继续检索', (tester) async {
    for (final multi in [false, true]) {
      for (final clear in [false, true]) {
        final key = GlobalKey<SelectState<String>>();
        final queries = <String>[];
        final changes = <Object?>[];
        final single = ValueNotifier<String?>('a');
        final many = ValueNotifier<List<String>>(['a']);
        addTearDown(single.dispose);
        addTearDown(many.dispose);
        await tester.pumpWidget(
          host(
            multi
                ? Select<String>.multi(
                    key: key,
                    options: options,
                    modelValues: many,
                    onValuesChanged: changes.add,
                    searchable: true,
                    clearable: true,
                    onQueryChanged: queries.add,
                  )
                : Select<String>(
                    key: key,
                    options: options,
                    modelValue: single,
                    onChanged: changes.add,
                    searchable: true,
                    clearable: true,
                    onQueryChanged: queries.add,
                  ),
          ),
        );
        final state = key.currentState!;
        await tester.tap(find.byType(Input));
        await tester.pumpAndSettle();
        final input = state.searchInputKey.currentState!;
        if (multi) tester.testTextInput.enterText('a');
        final draft = multi ? 'aha' : 'ha';
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: draft,
            selection: TextSelection.collapsed(offset: draft.length),
            composing: TextRange(start: draft.length - 2, end: draft.length),
          ),
        );
        await tester.pumpAndSettle();
        state.choose('b');
        expect(input.isComposing, isTrue, reason: '禁用项不应打断组字');
        expect(changes, isEmpty);
        await tester.tap(clear ? find.byKey(const ValueKey('select-clear')) : option('c'));
        await tester.pumpAndSettle();
        expect(state.searchInputKey.currentState, same(input));
        expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
        expect(tester.testTextInput.hasAnyClients, isTrue);
        expect(input.isComposing, isFalse);
        expect(input.text, clear || multi ? '' : 'Gamma');
        expect(state.queryModel.value, input.text);
        expect(state.isOpen, clear || multi);
        expect(state.query, isEmpty);
        expect(state.visibleOptions, options);
        expect(changes, [
          multi ? (clear ? [] : ['a', 'c']) : (clear ? null : 'c'),
        ]);
        expect(queries, multi ? ['a'] : isEmpty);
        tester.testTextInput.enterText('Gam');
        await tester.pumpAndSettle();
        expect(queries, [if (multi) 'a', 'Gam']);
        expect(state.visibleOptions.single.value, 'c');
        expect(changes, hasLength(1));
      }
    }
  });

  testWidgets('键盘聚焦已选值后直接键入，首次查询不拼接当前显示标签', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    final queries = <String>[];
    await tester.pumpWidget(
      host(Select(key: key, options: options, modelValue: model, searchable: true, onQueryChanged: queries.add)),
    );
    final state = key.currentState!;
    state.triggerFocusNode.requestFocus();
    await tester.pumpAndSettle();
    expect(state.isOpen, isFalse);
    final input = state.searchInputKey.currentState!;
    expect(input.text, 'Alpha');
    input.insertText('Ga');
    await tester.pumpAndSettle();
    expect(state.isOpen, isTrue);
    expect(queries, ['Ga']);
    expect(state.visibleOptions.single.value, 'c');
    expect(state.value, 'a');
    state.close();
    await tester.pumpAndSettle();
    model.value = 'c';
    await tester.pumpAndSettle();
    expect(input.text, 'Gamma');
    input.insertText('Al');
    await tester.pumpAndSettle();
    expect(queries, ['Ga', 'Al']);
    expect(state.visibleOptions.single.value, 'a');
  });

  testWidgets('组字中点面板外部放弃搜索，失焦提交不重新拉起键盘和面板', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final queries = <String>[];
    final opens = <bool>[];
    await tester.pumpWidget(
      host(
        Select(
          key: key,
          options: options,
          value: 'a',
          searchable: true,
          onQueryChanged: queries.add,
          onOpenChanged: opens.add,
        ),
      ),
    );
    final state = key.currentState!;
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    final input = state.searchInputKey.currentState!;
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Ga',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump();
    expect(input.isComposing, isTrue);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(opens, [true, false]);
    expect(queries, isEmpty);
    expect(state.triggerFocusNode.hasPrimaryFocus, isFalse);
    expect(state.isOpen, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(state.value, 'a');
    expect(input.text, 'Alpha');
    expect(state.query, isEmpty);
  });

  testWidgets('Iterable 业务值是一条多选候选，不按整组值批量替换', (tester) async {
    const pair = [1, 2];
    final key = GlobalKey<SelectState<List<int>>>();
    final model = ValueNotifier<List<List<int>>>([]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        Select<List<int>>.multi(
          key: key,
          options: const [SelectOption(value: pair, label: '组合 A')],
          modelValues: model,
        ),
      ),
    );
    final state = key.currentState!;
    state.open();
    await tester.pumpAndSettle();
    state.choose(pair);
    await tester.pumpAndSettle();
    expect(model.value, [pair]);
    expect(state.displayText, '组合 A');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(model.value, isEmpty);
    expect(state.isOpen, isTrue);
  });
}
