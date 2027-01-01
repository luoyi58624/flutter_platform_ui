import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show PageView, PageDriver;
import 'package:flutter/widgets.dart' as flutter show PageView, PageController, SingleChildScrollView;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  // 两个面板可以同时处于挂载状态。表单、数据、焦点与纵向滚动位置各自独立。
  ({Widget view, GlobalKey<FormState> key, FocusNode focus, ScrollController scroll}) panel({bool radio = false}) {
    final key = GlobalKey<FormState>();
    final focus = FocusNode();
    final scroll = ScrollController();
    addTearDown(focus.dispose);
    addTearDown(scroll.dispose);
    final view = Form(
      key: key,
      model: <String, dynamic>{'name': null},
      rules: const {
        'name': [RequiredFormRule(message: '请选择报名人')],
      },
      child: flutter.SingleChildScrollView(
        controller: scroll,
        child: Column(
          children: [
            const SizedBox(height: 860),
            FormItem(
              prop: 'name',
              growForError: true,
              child: radio
                  ? RadioGroup<String>(
                      child: Radio(value: 'user', focusNode: focus),
                    )
                  : Input(focusNode: focus),
            ),
            const SizedBox(height: 620),
          ],
        ),
      ),
    );
    return (view: view, key: key, focus: focus, scroll: scroll);
  }

  for (final nested in [false, true]) {
    testWidgets('${nested ? '内层导航栈顶被父级透明路由覆盖' : '切换路由'}：旧表单延迟提交不会把新输入写回旧记录', (tester) async {
      final old = panel();
      final main = GlobalKey<NavigatorState>();
      final current = GlobalKey<InputState>();
      await tester.pumpWidget(
        App(
          child: ElTestApp(
            navigatorKey: main,
            home: nested
                ? Navigator(
                    onGenerateRoute: (settings) =>
                        PageRouteBuilder(settings: settings, pageBuilder: (_, _, _) => old.view),
                  )
                : old.view,
          ),
        ),
      );
      old.scroll.jumpTo(42);
      main.currentState!.push(
        PageRouteBuilder<void>(
          opaque: !nested,
          pageBuilder: (_, _, _) => Center(
            child: SizedBox(width: 260, child: Input(key: current, autofocus: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(current.currentState!.focused, isTrue);
      expect(old.key.currentState!.submit(), isFalse);
      await tester.pumpAndSettle();
      expect(current.currentState!.focused, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('孟诚');
      await tester.pumpAndSettle();
      expect(current.currentState!.text, '孟诚');
      expect(old.key.currentState!.formData['name'], isNull);
      expect(old.key.currentState!.errorMessages, {'name': '请选择报名人'});
      expect(old.scroll.offset, 42);
      main.currentState!.pop();
      await tester.pumpAndSettle();
      expect(old.scroll.offset, 42);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('透明路由保留底层主焦点时，窗口变化不把底层表单拉回错误项', (tester) async {
    final old = panel(radio: true);
    final main = GlobalKey<NavigatorState>();
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      App(
        child: ElTestApp(navigatorKey: main, home: old.view),
      ),
    );
    expect(old.key.currentState!.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(old.focus.hasPrimaryFocus, isTrue);
    expect(old.scroll.offset, greaterThan(0));
    old.scroll.jumpTo(37);
    await tester.pumpAndSettle();
    main.currentState!.push(
      PageRouteBuilder<void>(opaque: false, requestFocus: false, pageBuilder: (_, _, _) => const SizedBox.expand()),
    );
    await tester.pumpAndSettle();
    expect(old.focus.hasPrimaryFocus, isTrue);
    tester.view.physicalSize = const Size(420, 320);
    await tester.pumpAndSettle();
    expect(old.scroll.offset, 37);
    main.currentState!.pop();
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(340, 320);
    await tester.pumpAndSettle();
    expect(old.scroll.offset, 37);
    expect(tester.takeException(), isNull);
  });

  for (final fraction in [null, 1.0, .84]) {
    final title = switch (fraction) {
      null => 'IndexedStack 保活',
      1.0 => 'Flutter PageView 预加载',
      _ => 'core PageView 露出部分相邻页',
    };
    testWidgets('$title：后台提交只校验，不切回旧页或改变原有滚动位置', (tester) async {
      final old = panel();
      final current = panel();
      final pages = PageDriver(viewportFraction: fraction ?? 1);
      final native = flutter.PageController();
      addTearDown(native.dispose);
      addTearDown(pages.dispose);
      final views = [old.view, current.view];
      await tester.pumpWidget(
        App(
          child: ElTestApp(
            home: switch (fraction) {
              null => IndexedStack(index: 1, children: views),
              1.0 => flutter.PageView(controller: native, allowImplicitScrolling: true, children: views),
              _ => PageView(controller: pages, allowImplicitScrolling: true, children: views),
            },
          ),
        ),
      );
      if (fraction == 1) {
        native.jumpToPage(1);
      } else if (fraction != null) {
        pages.jumpToPage(1);
      }
      await tester.pumpAndSettle();
      old.scroll.jumpTo(63);
      current.focus.requestFocus();
      await tester.pumpAndSettle();
      final currentOffset = current.scroll.offset;
      expect(old.key.currentState!.submit(), isFalse);
      await tester.pumpAndSettle();
      if (fraction != null) expect(fraction == 1 ? native.page : pages.page, 1);
      expect(current.focus.hasPrimaryFocus, isTrue);
      expect(current.scroll.offset, currentOffset);
      expect(old.scroll.offset, 63);
      expect(old.key.currentState!.errorMessages.keys, ['name']);
    });
  }

  for (final sameFrame in [true, false]) {
    testWidgets('提交${sameFrame ? '同帧' : '持焦后'}切换分页：后续定位不能把页面拉回仍露出一角的旧表单', (tester) async {
      final old = panel(radio: true);
      final pages = PageDriver(viewportFraction: .84);
      addTearDown(pages.dispose);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        App(
          child: ElTestApp(
            home: PageView(
              controller: pages,
              allowImplicitScrolling: true,
              children: [old.view, const SizedBox.expand()],
            ),
          ),
        ),
      );
      expect(old.key.currentState!.submit(), isFalse);
      if (!sameFrame) {
        await tester.pumpAndSettle();
        expect(old.focus.hasPrimaryFocus, isTrue);
        expect(old.scroll.offset, greaterThan(0));
      }
      old.scroll.jumpTo(51);
      pages.jumpToPage(1);
      await tester.pumpAndSettle();
      expect(pages.page, 1);
      expect(old.scroll.offset, 51);
      tester.view.physicalSize = const Size(800, 320);
      await tester.pumpAndSettle();
      expect(pages.page, 1);
      expect(old.scroll.offset, 51);
    });
  }

  testWidgets('并排表单在同帧先后接焦，只滚动最后取得主焦点的面板；暂停动画不会阻止普通离屏定位', (tester) async {
    final first = panel(radio: true);
    final second = panel(radio: true);
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Row(
            children: [
              Expanded(child: first.view),
              Expanded(child: TickerMode(enabled: false, child: second.view)),
            ],
          ),
        ),
      ),
    );
    expect(first.key.currentState!.submit(), isFalse);
    expect(second.key.currentState!.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(first.scroll.offset, 0);
    expect(second.focus.hasPrimaryFocus, isTrue);
    expect(second.scroll.offset, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
