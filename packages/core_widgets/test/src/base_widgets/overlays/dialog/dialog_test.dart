import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show KeyRepeatEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show Text;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  const home = SizedBox.expand(key: ValueKey('home'));
  const panel = SizedBox(width: 240, height: 100, key: ValueKey('panel'));
  final sheet = find.byWidget(panel);

  Future<BuildContext> mount(WidgetTester tester, {TransitionBuilder? builder}) async {
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          builder: builder,
          home: Div(
            style: Style(vars: {#answer: 42}),
            child: home,
          ),
        ),
      ),
    );
    return tester.element(find.byWidget(home));
  }

  testWidgets('默认面板有白底圆角，实例样式不混入默认或祖先外观', (tester) async {
    final surface = find.descendant(of: find.byType(Dialog), matching: find.byType(Div)).first;
    await tester.pumpWidget(
      const ElTestApp(
        home: Center(child: Dialog(child: panel)),
      ),
    );
    final style = tester.widget<Div>(surface).style!;
    expect(style.bgColor, const Color(0xffffffff));
    expect(style.borderRadius, BorderRadius.circular(8));
    expect(style.padding, const EdgeInsets.all(16));

    const local = Style(width: 280);
    await tester.pumpWidget(
      const ElTestApp(
        home: Div(
          style: .new(vars: {Tokens.dialog: Style(bgColor: .new(0xff123456))}),
          child: Dialog(style: local, child: panel),
        ),
      ),
    );
    expect(tester.widget<Div>(surface).style, same(local));
  });

  testWidgets('对话框读取 Navigator 上方而非调用处的变量，面板透明区域不触发遮罩关闭', (tester) async {
    final context = await mount(
      tester,
      builder: (_, navigator) => Div(
        style: const .new(vars: {#answer: 7}),
        child: navigator,
      ),
    );
    expect(Div.of(context).getVar<int>(#answer), 42);
    final result = Dialog.show<int>(context, builder: (_) => panel);
    await tester.pumpAndSettle();
    expect(Div.of(tester.element(sheet)).getVar<int>(#answer), 7);
    await tester.tapAt(tester.getCenter(sheet));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    Navigator.of(context).pop(7);
    await tester.pumpAndSettle();
    expect(await result, 7);
  });

  testWidgets('退出按当前方向取反向曲线，中途关闭也不沿用进入曲线', (tester) async {
    final context = await mount(tester);
    for (final interrupt in [false, true]) {
      final result = Dialog.show<void>(context, builder: (_) => panel);
      await tester.pump();
      if (interrupt) {
        await tester.pump(Duration(milliseconds: 75));
      } else {
        await tester.pumpAndSettle();
      }
      Navigator.of(context).pop();
      await tester.pump();
      await tester.pump(Duration(milliseconds: interrupt ? 30 : 75));
      final fade = tester.widget<FadeTransition>(find.ancestor(of: sheet, matching: find.byType(FadeTransition)).first);
      expect(fade.opacity.value, closeTo(interrupt ? .09 : .25, .001));
      await tester.pumpAndSettle();
      await result;
    }
  });

  testWidgets('遮罩和返回键尊重父子 PopScope，显式 pop 始终可用', (tester) async {
    final context = await mount(tester);
    for (final parent in [true, false]) {
      final result = Dialog.show<String>(
        context,
        dismissible: parent,
        builder: (_) => PopScope<String>(canPop: false, child: panel),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(Offset(10, 10));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      Navigator.of(context).pop('done');
      await tester.pumpAndSettle();
      expect(await result, 'done');
    }
    final result = Dialog.show<void>(context, builder: (_) => panel);
    await tester.pumpAndSettle();
    await tester.tapAt(Offset(10, 10));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    await result;
  });

  testWidgets('避开安全区和键盘并支持停靠，穿透仅影响面板外指针', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      ElTestApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: EdgeInsets.only(top: 24), viewInsets: EdgeInsets.only(bottom: 300)),
          child: child!,
        ),
        home: Div(
          event: Event(onTap: (_) => taps++),
          child: home,
        ),
      ),
    );
    final context = tester.element(find.byWidget(home));
    final result = Dialog.show<void>(
      context,
      alignment: Alignment.bottomRight,
      ignoreModalPointer: true,
      builder: (_) => panel,
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(sheet), Rect.fromLTWH(550, 190, 240, 100));
    await tester.tapAt(Offset(40, 100));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(sheet, findsOneWidget);
    await tester.tapAt(tester.getCenter(sheet));
    expect(taps, 1);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });

  testWidgets('对话框和抽屉叠放，底层没有可聚焦控件时，长按 Escape 只退出顶层', (tester) async {
    final context = await mount(tester);
    const content = SizedBox(key: ValueKey('top'), width: 180, height: 100);
    for (final drawerBelow in [false, true]) {
      final bottom = drawerBelow
          ? Drawer.show<void>(context, child: panel)
          : Dialog.show<void>(context, builder: (_) => panel);
      await tester.pumpAndSettle();
      final top = drawerBelow
          ? Dialog.show<void>(context, builder: (_) => content)
          : Drawer.show<void>(context, child: content);
      await tester.pumpAndSettle();
      expect(find.byWidget(content), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byWidget(content), findsNothing);
      await top;
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await bottom;
    }
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('抽屉和对话框不抢子控件焦点或连发，Tab 保持闭环，关闭还焦', (tester) async {
    final origin = FocusNode();
    final first = FocusNode();
    final last = FocusNode();
    addTearDown(origin.dispose);
    addTearDown(first.dispose);
    addTearDown(last.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: Focus(focusNode: origin, autofocus: true, child: home),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byWidget(home));
    for (final drawer in [false, true]) {
      expect(origin.hasPrimaryFocus, isTrue);
      var repeats = 0;
      final body = Column(
        mainAxisSize: .min,
        children: [
          Focus(
            focusNode: first,
            autofocus: true,
            onKeyEvent: (_, event) {
              if (event.logicalKey != LogicalKeyboardKey.escape) return .ignored;
              if (event is KeyRepeatEvent) repeats++;
              return .handled;
            },
            child: panel,
          ),
          Focus(focusNode: last, child: SizedBox.square(dimension: 40)),
        ],
      );
      final result = drawer
          ? Drawer.show<void>(context, child: body)
          : Dialog.show<void>(context, builder: (_) => body);
      await tester.pumpAndSettle();
      expect(first.hasPrimaryFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(repeats, 1);
      for (final next in [last, first, last]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(next.hasPrimaryFocus, isTrue);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape), isFalse);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(origin.hasPrimaryFocus, isTrue);
      await result;
    }
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('默认焦点闭环并在关闭后恢复原输入框，根导航器可选', (tester) async {
    final origin = FocusNode();
    final first = FocusNode();
    final last = FocusNode();
    addTearDown(origin.dispose);
    addTearDown(first.dispose);
    addTearDown(last.dispose);
    final nested = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Navigator(
          key: nested,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => Focus(focusNode: origin, autofocus: true, child: home),
          ),
        ),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byWidget(home));
    expect(origin.hasFocus, isTrue);
    final result = Dialog.show<int>(
      context,
      useRootNavigator: true,
      builder: (context) => Column(
        mainAxisSize: .min,
        children: [
          Focus(focusNode: first, autofocus: true, child: flutter.Text('first')),
          Focus(focusNode: last, child: flutter.Text('last')),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(first.hasFocus, isTrue);
    last.requestFocus();
    await tester.pump();
    last.nextFocus();
    await tester.pump();
    expect(first.hasFocus, isTrue);
    expect(nested.currentState!.canPop(), isFalse);
    Navigator.of(context, rootNavigator: true).pop(9);
    await tester.pumpAndSettle();
    expect(await result, 9);
    expect(origin.hasFocus, isTrue);
  });

  testWidgets('调用点的局部 RTL 随对话框跨路由，方向性留白和对齐按同一方向解析', (tester) async {
    await tester.pumpWidget(
      const ElTestApp(
        home: Directionality(textDirection: .rtl, child: home),
      ),
    );
    final context = tester.element(find.byWidget(home));
    final result = Dialog.show<void>(
      context,
      alignment: AlignmentDirectional.centerStart,
      insetPadding: EdgeInsetsDirectional.only(start: 20, end: 10),
      builder: (_) => panel,
    );
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(sheet)), TextDirection.rtl);
    expect(tester.getTopLeft(sheet), Offset(540, 250));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });
}
