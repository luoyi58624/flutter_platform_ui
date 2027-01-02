import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

class _DecoratedTabs extends Tabs<int> {
  const _DecoratedTabs({required super.tabs, super.autofocus});

  @override
  TabsState<int> createState() => _DecoratedState();
}

class _DecoratedState extends TabsState<int> {
  @override
  Widget buildStrip(BuildContext context, Widget strip) => Row(
    children: [
      Expanded(child: strip),
      const SizedBox(width: 76),
    ],
  );
}

void main() {
  Finder row(String label) =>
      find.byWidgetPredicate((w) => w is Div && w.child == label && w.semantics?.properties.role == SemanticsRole.tab);
  Widget host(Widget child, {double width = 320, TextDirection direction = .ltr}) => ElTestApp(
    home: Directionality(
      textDirection: direction,
      child: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  testWidgets('页签默认高亮选中项，单项样式替换共享外观且保留尺寸约束', (tester) async {
    const items = <TabItem<int>>[.new(value: 1, label: 'A'), .new(value: 2, label: 'B', style: .new())];
    await tester.pumpWidget(host(const Tabs<int>(tabs: items)));
    expect(tester.renderObject<RenderDiv>(row('A')).committedResolvedStyle.box.bgColor, const Color(0xfff4f7fc));
    expect(tester.widget<Div>(row('B')).style?.borderRadius, isNull);

    await tester.pumpWidget(
      host(
        const Tabs<int>(
          tabs: items,
          tabStyle: .new(bgColor: .new(0xff123456)),
        ),
      ),
    );
    expect(tester.widget<Div>(row('A')).style?.borderRadius, isNull);
    expect(tester.widget<Div>(row('B')).style?.bgColor, isNull);
    expect(tester.getSize(row('B')).height, 40);
  });

  testWidgets('首次可用页签默认选中，正文惰性保留且隐藏页不持焦或运行动画', (tester) async {
    final draft = ValueNotifier('draft');
    addTearDown(draft.dispose);
    final first = GlobalKey<InputState>();
    final second = GlobalKey<InputState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      host(
        Tabs<int>(
          tabs: [
            TabItem(value: 0, label: 'Disabled', disabled: true),
            TabItem(
              value: 1,
              label: 'A',
              child: Input(key: first, modelValue: draft, focusNode: focus),
            ),
            TabItem(
              value: 2,
              label: 'B',
              child: Input(key: second),
            ),
          ],
        ),
      ),
    );
    expect(tester.widget<Div>(row('A')).selected, true);
    expect(second.currentState, isNull);
    final editor = first.currentState!;
    focus.requestFocus();
    editor.insertText(' edited');
    await tester.pumpAndSettle();
    await tester.tap(row('B'));
    await tester.pumpAndSettle();
    expect(first.currentState, same(editor));
    expect(focus.hasPrimaryFocus, false);
    expect(TickerMode.valuesOf(first.currentContext!).enabled, false);
    expect(find.byWidgetPredicate((w) => w is Input), findsOneWidget);
    await tester.tap(row('A'));
    await tester.pumpAndSettle();
    expect(first.currentState!.text, 'draft edited');
    expect(TickerMode.valuesOf(first.currentContext!).enabled, true);
  });

  testWidgets('外部模型不重复通知，不存在值和删除当前页只显示回退，不回写或绑定表单', (tester) async {
    final model = ValueNotifier<String?>('missing');
    addTearDown(model.dispose);
    final changes = <String?>[];
    final form = GlobalKey<FormState>();
    Widget scene(List<String> values) => host(
      Form(
        key: form,
        model: {'unrelated': 'original'},
        child: FormItem(
          prop: 'unrelated',
          child: Tabs<String>(
            modelValue: model,
            onChanged: changes.add,
            tabs: [
              for (final v in values)
                TabItem(
                  value: v,
                  label: v,
                  child: Div(child: 'page $v'),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(scene(['a', 'b']));
    expect(tester.widget<Div>(row('a')).selected, true);
    expect(model.value, 'missing');
    expect(changes, isEmpty);
    expect(form.currentState!.fields, isEmpty);
    model.value = 'b';
    await tester.pumpAndSettle();
    expect(changes, ['b']);
    expect(tester.widget<Div>(row('b')).selected, true);
    await tester.pumpWidget(scene(['a']));
    await tester.pumpAndSettle();
    expect(model.value, 'b');
    expect(changes, ['b']);
    expect(tester.widget<Div>(row('a')).selected, true);
    await tester.pumpWidget(scene([]));
    await tester.pumpAndSettle();
    expect(find.byType(Tabs<String>), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('无效外部值只在用户显式激活回退项后写回，重复点击不产生重复通知', (tester) async {
    final model = ValueNotifier<int?>(99);
    final changed = <int?>[];
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        Tabs<int>(
          modelValue: model,
          onChanged: changed.add,
          tabs: const [
            TabItem(value: 1, label: 'A'),
            TabItem(value: 2, label: 'B'),
          ],
        ),
      ),
    );
    expect(model.value, 99);
    expect(tester.widget<Div>(row('A')).selected, isTrue);
    for (var i = 0; i < 2; i++) {
      await tester.tap(row('A'));
      await tester.pumpAndSettle();
    }
    expect(model.value, 1);
    expect(changed, [1]);
    await tester.tap(row('B'));
    await tester.pumpAndSettle();
    expect(changed, [1, 2]);
  });

  testWidgets('整栏放得下时，首次布局、按下与往返切换均不启动横向滚动', (tester) async {
    await tester.pumpWidget(
      host(
        ScrollConfiguration(
          behavior: const ScrollBehavior().copyWith(platform: .windows),
          child: const Tabs<int>(
            tabStyle: .new(maxWidth: 264),
            tabs: [
              .new(value: 1, label: '草稿'),
              .new(value: 2, label: '预览'),
            ],
          ),
        ),
        width: 640,
      ),
    );
    final strip = Scroll.maybeOf(tester.element(row('草稿')), axis: .horizontal)!;
    final origin = tester.getTopLeft(row('草稿'));
    expect(strip.maxScrollExtent, 0);
    expect(strip.isScrolling.value, isFalse);
    for (final name in ['预览', '草稿']) {
      final press = await tester.startGesture(tester.getCenter(row(name)), kind: .mouse);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 80));
      expect(tester.getTopLeft(row('草稿')), origin);
      await press.up();
      await tester.pump();
      // 不能只看动画结束：回弹平台即使曾越界，最终也会停在 0。
      expect(strip.isScrolling.value, isFalse);
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(row(name)).selected, isTrue);
      expect(strip.offset, 0);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('窄栏只在邻项余量不足时滚动，切换目标可打断滚动：${direction.name}', (tester) async {
      final model = ValueNotifier<int?>(0);
      addTearDown(model.dispose);
      await tester.pumpWidget(
        host(
          Tabs<int>(
            modelValue: model,
            tabs: [for (var i = 0; i < 6; i++) .new(value: i, label: 'T$i')],
          ),
          width: 215,
          direction: direction,
        ),
      );
      await tester.pumpAndSettle();
      final strip = Scroll.maybeOf(tester.element(row('T0')), axis: .horizontal)!;
      await tester.tap(row('T1'));
      await tester.pumpAndSettle();
      expect(strip.offset, 0);
      model.value = 2;
      await tester.pumpAndSettle();
      // 补齐被挡住的 25，再给 T3 留出半个最小项。
      expect(strip.offset, 25 + 40);
      model.value = 5;
      await tester.pump();
      await tester.pump();
      await tester.pump(const .new(milliseconds: 24));
      final interrupted = strip.offset;
      expect(interrupted, inExclusiveRange(65, 120));
      // 目标改回仍完整可见的 T2，前一条动画不能继续把它带出视口。
      model.value = 2;
      await tester.pump();
      await tester.pumpAndSettle();
      expect(strip.offset, interrupted);
      model.value = 0;
      await tester.pumpAndSettle();
      expect(strip.offset, 0);
    });
  }

  testWidgets('窄屏键盘揭示末项，RTL/宽度切换保留焦点且移焦不改变选择', (tester) async {
    Widget scene(double width) => host(
      Tabs<int>(
        autofocus: true,
        tabStyle: const .new(minWidth: 90),
        tabs: [
          for (var i = 0; i < 6; i++)
            TabItem(
              value: i,
              label: 'Tab $i',
              disabled: i == 4,
              child: Div(child: 'page $i'),
            ),
        ],
      ),
      width: width,
      direction: .rtl,
    );
    await tester.pumpWidget(scene(600));
    await tester.pumpAndSettle();
    final node = tester.widget<Div>(row('Tab 0')).focusNode!;
    await tester.pumpWidget(scene(240));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('Tab 0')).focusNode, same(node));
    expect(node.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('Tab 5')).focusNode!.hasPrimaryFocus, true);
    expect(row('Tab 5').hitTestable(), findsOneWidget);
    expect(tester.widget<Div>(row('Tab 0')).selected, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('Tab 5')).selected, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('Tab 3')).focusNode!.hasPrimaryFocus, true);
  });

  testWidgets('关闭保留策略后旧正文释放，禁用页签没有读屏激活动作', (tester) async {
    final first = GlobalKey<InputState>();
    await tester.pumpWidget(
      host(
        Tabs<int>(
          keepAlive: false,
          tabs: [
            TabItem(
              value: 1,
              label: 'A',
              child: Input(key: first),
            ),
            TabItem(value: 2, label: 'B', child: SizedBox(height: 20)),
            TabItem(value: 3, label: 'C', disabled: true),
          ],
        ),
      ),
    );
    expect(first.currentState, isNotNull);
    await tester.tap(row('B'));
    await tester.pumpAndSettle();
    expect(first.currentState, isNull);
    expect(tester.widget<Div>(row('C')).semantics!.properties.onTap, isNull);
  });

  testWidgets('宽屏可按标题自然宽度排列，切换选中和缩窄后仍揭示末项', (tester) async {
    Widget stage(double width, int value) => host(
      Tabs<int>(
        value: value,
        tabStyle: const .new(minWidth: 32),
        equalWidth: false,
        tabs: const [
          TabItem(value: 1, label: 'A'),
          TabItem(value: 2, label: 'A much longer label'),
          TabItem(value: 3, label: 'End'),
        ],
      ),
      width: width,
    );
    await tester.pumpWidget(stage(580, 1));
    await tester.pumpAndSettle();
    expect(tester.getSize(row('A')).width, 32);
    expect(tester.getSize(row('A much longer label')).width, greaterThan(100));
    expect(tester.getSize(row('End')).width, lessThan(100));
    await tester.pumpWidget(stage(115, 3));
    await tester.pumpAndSettle();
    expect(row('End').hitTestable(), findsOne);
    expect(row('A').hitTestable(), findsNothing);
    expect(tester.widget<Div>(row('End')).selected, isTrue);
  });

  testWidgets('父级只刷新正文时保留手动滚动位置，选择和标题重排仍揭示选中项', (tester) async {
    Widget view(int revision, {int value = 0, bool reverse = false}) => host(
      Tabs<int>(
        value: value,
        tabs: [
          for (final i in List.generate(8, (i) => reverse ? 7 - i : i))
            TabItem(
              value: i,
              label: 'Tab $i',
              child: SizedBox(height: 10 + revision.toDouble()),
            ),
        ],
      ),
      width: 161,
    );
    await tester.pumpWidget(view(0));
    await tester.pumpAndSettle();
    final position = Scroll.of(tester.element(row('Tab 0')));
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(row('Tab 7').hitTestable(), findsOne);
    await tester.pumpWidget(view(1));
    await tester.pumpAndSettle();
    expect(row('Tab 7').hitTestable(), findsOne);
    expect(row('Tab 0').hitTestable(), findsNothing);
    await tester.pumpWidget(view(2, value: 1));
    await tester.pumpAndSettle();
    expect(row('Tab 1').hitTestable(), findsOne);
    await tester.pumpWidget(view(3, value: 1, reverse: true));
    await tester.pumpAndSettle();
    expect(row('Tab 1').hitTestable(), findsOne);
  });

  testWidgets('标题栏装饰不限制下方正文，键盘揭示使用装饰后的真实宽度', (tester) async {
    final panel = GlobalKey();
    await tester.pumpWidget(
      host(
        _DecoratedTabs(
          autofocus: true,
          tabs: [
            for (int i = 0; i < 4; ++i)
              TabItem(
                value: i,
                label: 'Tab $i',
                child: SizedBox(key: i == 3 ? panel : null, height: 10, width: double.infinity),
              ),
          ],
        ),
        width: 324,
      ),
    );
    await tester.pumpAndSettle();
    expect(row('Tab 3').hitTestable(), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(row('Tab 3').hitTestable(), findsOne);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(panel)).width, 324);
  });

  testWidgets('无界宽度按页签自然宽度收缩，不要求强制占满', (tester) async {
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: UnconstrainedBox(
            child: Tabs<int>(
              tabs: [TabItem(value: 1, label: 'A', child: SizedBox(width: 40, height: 20))],
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(row('A')).width, 80);
    expect(tester.takeException(), isNull);
  });
}
