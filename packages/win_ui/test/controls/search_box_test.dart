import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  late FocusNode focus;
  late GlobalKey<WinSearchBoxState<int>> field;
  late List<int> selected;
  late List<String> submitted;
  late ValueNotifier<String> query;
  final choices = [
    const SelectOption(value: 2, label: '设备设置', leading: WinIcon(.bluetooth)),
    const SelectOption(value: 5, label: '备份设置', disabled: true),
    const SelectOption(value: 8, label: '显示设置', trailing: '系统'),
  ];
  setUp(() {
    focus = FocusNode();
    field = GlobalKey<WinSearchBoxState<int>>();
    selected = [];
    submitted = [];
    query = ValueNotifier('');
  });
  tearDown(() {
    query.dispose();
    focus.dispose();
  });
  Widget build({bool disabled = false, int? count, bool fallback = false}) => WinStage.build(
    WinSearchBox<int>(
      key: field,
      modelValue: query,
      autofocus: true,
      disabled: disabled,
      focusNode: focus,
      suggestions: (q) => count != null
          ? List.generate(count, (i) => SelectOption(value: i, label: '$q 设备 $i'))
          : q == '未知'
          ? []
          : choices,
      onSelected: fallback ? null : selected.add,
      onSubmitted: submitted.add,
      maxHeight: 160,
    ),
    dark: count != null,
    fluent: true,
    width: count != null ? 154 : 288,
    scale: count != null ? 1.7 : 1,
    rtl: count != null,
  );
  Future<void> type(WidgetTester t, String value) async {
    t.testTextInput.enterText(value);
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  Finder option(int value) => find.byKey(ValueKey(value));

  testWidgets('历史框 F4 和按钮列出全部，上下回填不会执行，第二次回车才提交', (t) async {
    await t.pumpWidget(
      WinStage.build(
        WinSearchBox<int>(
          key: field,
          autofocus: true,
          historyMode: true,
          focusNode: focus,
          modelValue: query,
          suggestions: (value) => choices.where((c) => c.text.startsWith(value)).toList(),
          onSelected: selected.add,
          onSubmitted: submitted.add,
        ),
      ),
    );
    await t.pumpAndSettle();
    await press(t, .f4);
    expect(option(2), findsOne);
    await press(t, .arrowDown);
    await press(t, .arrowDown);
    await press(t, .enter);
    expect(query.value, '显示设置');
    expect(selected, [8]);
    expect(submitted, isEmpty);
    expect(field.currentState!.isOpen, false);
    await press(t, .enter);
    expect(submitted, ['显示设置']);
    final button = find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '显示历史记录');
    await t.tap(button);
    await t.pumpAndSettle();
    expect(option(2), findsOne);
    await t.tap(option(2));
    await t.pumpAndSettle();
    expect(query.value, '设备设置');
    expect(submitted, ['显示设置']);
    expect(focus.hasPrimaryFocus, true);
    await type(t, '任意输入');
    expect(query.value, '任意输入');
    expect(field.currentState!.isOpen, false);
    await press(t, .arrowUp);
    expect(field.currentState!.isOpen, true);
    expect(option(2), findsOne);
    await press(t, .escape);
    expect(query.value, '任意输入');
    expect(field.currentState!.isOpen, false);
  });

  testWidgets('自由输入框和候选同宽，方向键跳过不可用项，Enter 与原文提交互斥', (t) async {
    await t.pumpWidget(build());
    await t.pumpAndSettle();
    final rect = t.getRect(find.byType(WinInput));
    expect(rect.size, const Size(288, 32));
    expect(focus.hasPrimaryFocus, isTrue);
    await type(t, '设置');
    expect(t.getRect(option(2)).width, closeTo(rect.width - 2, .1));
    expect(t.getRect(option(2)).top, greaterThanOrEqualTo(rect.bottom));
    await press(t, .arrowDown);
    await press(t, .arrowDown);
    expect(t.widget<WinSelectionItem>(option(8)).selected, isTrue);
    expect(query.value, '设置');
    await press(t, .enter);
    expect(selected, [8]);
    expect(field.currentState!.isOpen, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(submitted, isEmpty);
    await type(t, '未知');
    expect(field.currentState!.isOpen, isFalse);
    await press(t, .enter);
    expect(submitted, ['未知']);
  });

  testWidgets('组字不搜索，确认后点建议，不抢输入焦点或替换正文', (t) async {
    await t.pumpWidget(build());
    await t.pumpAndSettle();
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'she',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    await t.pumpAndSettle();
    await press(t, .arrowDown);
    await press(t, .enter);
    expect(selected, isEmpty);
    expect(submitted, isEmpty);
    expect(option(2), findsNothing);
    await type(t, '设');
    await t.tap(option(2));
    await t.pumpAndSettle();
    expect(selected, [2]);
    expect(query.value, '设');
    expect(focus.hasPrimaryFocus, isTrue);
    expect(option(2), findsNothing);
  });

  testWidgets('Esc、点外部保留原文，放大镜不提交高亮项，清空收起候选', (t) async {
    await t.pumpWidget(build());
    await t.pumpAndSettle();
    await type(t, '设置');
    await press(t, .escape);
    expect(option(2), findsNothing);
    expect(query.value, '设置');
    await press(t, .arrowUp);
    expect(t.widget<WinSelectionItem>(option(8)).selected, isTrue);
    await t.tap(find.byWidgetPredicate((w) => w is WinIcon && w.symbol == .search));
    await t.pumpAndSettle();
    expect(submitted, ['设置']);
    expect(selected, isEmpty);
    expect(option(8), findsNothing);
    await t.tap(find.byType(WinInput));
    await t.pumpAndSettle();
    expect(option(8), findsOne);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(option(8), findsNothing);
    expect(query.value, '设置');
    field.currentState!.requestFocus(selectAll: true);
    await t.pumpAndSettle();
    await type(t, '设');
    await t.tap(find.byWidgetPredicate((w) => w is WinIcon && w.symbol == .close));
    await t.pumpAndSettle();
    expect(query.value, isEmpty);
    expect(option(8), findsNothing);
  });

  testWidgets('重新构建保留选项值；外部更改及禁用时关闭，不提交过期内容', (t) async {
    await t.pumpWidget(build());
    await t.pumpAndSettle();
    await type(t, '查找');
    await press(t, .arrowDown);
    await t.pumpWidget(build());
    await t.pumpAndSettle();
    expect(t.widget<WinSelectionItem>(option(2)).selected, isTrue);
    query.value = '未知';
    await t.pumpAndSettle();
    expect(option(2), findsNothing);
    await type(t, '显示');
    expect(option(2), findsOne);
    await t.pumpWidget(build(disabled: true));
    await t.pumpAndSettle();
    expect(option(2), findsNothing);
    await press(t, .enter);
    expect(selected, isEmpty);
    expect(submitted, isEmpty);
  });

  testWidgets('万项按需建议：键盘高亮复用标题和其他行，点击、回车按位置提交新建的候选', (t) async {
    var reads = 0;
    var lookups = 0;
    final source = WinListSource<int>(
      itemCount: 10000,
      indexOfValue: (value) {
        lookups++;
        return value;
      },
      itemAt: (i) {
        reads++;
        return .new(value: i, label: '项目 $i');
      },
    );
    Widget search() =>
        WinStage.build(WinSearchBox<int>(autofocus: true, suggestions: (_) => source, onSelected: selected.add));
    await t.pumpWidget(search());
    await t.pumpAndSettle();
    await type(t, '项目');
    final first = t.widget<WinSelectionItem>(option(0));
    final other = t.widget<WinSelectionItem>(option(1));
    reads = 0;
    await press(t, .arrowDown);
    expect(reads, 1, reason: '首行可用且已在视口内，只需检查一个候选');
    expect(t.widget<WinSelectionItem>(option(0)).child, same(first.child));
    expect(t.widget<WinSelectionItem>(option(1)), same(other));
    await t.tap(option(0));
    await t.pumpAndSettle();
    expect(selected, [0]);
    await type(t, '更多项目');
    await press(t, .arrowUp);
    expect(option(9999).hitTestable(), findsOne);
    reads = 0;
    await t.pumpWidget(search());
    await t.pumpAndSettle();
    expect(lookups, 1);
    expect(reads, lessThan(100), reason: '刷新末项高亮不能从第一项开始查找');
    expect(t.widget<WinSelectionItem>(option(9999)).selected, isTrue);
    reads = 0;
    await t.sendKeyEvent(.enter);
    expect(reads, 1, reason: '确认末项不应重扫所有候选');
    expect(selected, [0, 9999]);
    await t.pumpAndSettle();
  });

  testWidgets('旧建议回调不能提交换序、禁用或新查询中的候选', (t) async {
    final items = [...choices];
    await t.pumpWidget(
      WinStage.build(
        WinSearchBox<int>(autofocus: true, suggestions: (q) => q == '旧' ? items : choices, onSelected: selected.add),
      ),
    );
    await t.pumpAndSettle();
    await type(t, '旧');
    final choose = t.widget<WinSelectionItem>(option(2)).onSelect;
    await press(t, .arrowDown);
    items[0] = items.removeLast();
    choose();
    await press(t, .enter);
    expect(selected, isEmpty, reason: '原来的键盘落点不能提交新占据该行的候选');
    items[0] = const .new(value: 2, disabled: true);
    choose();
    await type(t, '新');
    choose();
    expect(selected, isEmpty);
    await t.tap(option(2));
    await t.pumpAndSettle();
    expect(selected, [2]);
  });

  testWidgets('大字号 RTL 反向揭示最后一个候选；未传选中回调时提交标签', (t) async {
    await t.pumpWidget(build(count: 1000, fallback: true));
    await t.pumpAndSettle();
    await type(t, 'Windows');
    expect(option(999), findsNothing);
    await press(t, .arrowUp);
    expect(option(999).hitTestable(), findsOne);
    expect(option(0), findsNothing);
    await press(t, .enter);
    expect(submitted, ['Windows 设备 999']);
    expect(query.value, 'Windows');
  });

  testWidgets('右侧短说明靠尾部排列，不挤占半行标题空间', (t) async {
    const caption = ValueKey('caption'), detail = ValueKey('detail');
    await t.pumpWidget(
      WinStage.build(
        WinSearchBox<int>(
          autofocus: true,
          suggestions: (q) => const [
            SelectOption(
              value: 3,
              leading: WinIcon(.sliders),
              label: SizedBox(key: caption, width: 300, height: 14),
              trailing: SizedBox(key: detail, width: 24, height: 14),
            ),
          ],
        ),
        width: 336,
        fluent: true,
      ),
    );
    await t.pumpAndSettle();
    await type(t, '音量');
    final row = t.getRect(option(3));
    expect(t.getSize(find.byKey(caption)).width, greaterThan(224));
    expect(row.right - t.getTopRight(find.byKey(detail)).dx, closeTo(12, .1));
  });
}
