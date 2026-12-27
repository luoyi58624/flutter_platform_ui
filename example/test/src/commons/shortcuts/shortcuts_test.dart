import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/commons/shortcuts/index.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> shortcut(WidgetTester tester, {LogicalKeyboardKey key = LogicalKeyboardKey.keyP}) async {
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
  }

  Future<void> navigate(WidgetTester tester, LogicalKeyboardKey arrow) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(arrow);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> showMenu(WidgetTester tester) async {
    await tester.tapAt(const Offset(120, 80), kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester, String previous) async {
    expect(label('快捷键测试'), findsOneWidget);
    expect(find.byType(Menu), findsNothing);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label(previous), findsOneWidget);
    expect(label('快捷键测试'), findsNothing);
    expect(find.byType(Menu), findsNothing);
  }

  testWidgets('全局按键和首页按钮打开同一测试页，重复按键不会叠加页面', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    expect(label(defaultTargetPlatform == TargetPlatform.macOS ? '⌘P' : 'Ctrl+P'), findsOneWidget);
    await shortcut(tester);
    await shortcut(tester);
    await back(tester, 'Base UI');
    await tester.tap(label('打开测试页面'));
    await tester.pumpAndSettle();
    await back(tester, 'Base UI');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux}));

  testWidgets('菜单关闭和打开时都能按 Ctrl+P，也能点击菜单项，返回时菜单已关闭', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(label('右键菜单'));
    await tester.pumpAndSettle();
    await shortcut(tester);
    await back(tester, '右键菜单');
    for (final useKeyboard in [true, false]) {
      await showMenu(tester);
      expect(label('Ctrl+P'), findsOneWidget);
      if (useKeyboard) {
        await shortcut(tester);
      } else {
        await tester.tap(label('打开测试页面'));
        await tester.pumpAndSettle();
      }
      await back(tester, '右键菜单');
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('未绑定操作的拷贝项通过点击和快捷键都能关闭右键菜单', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(label('右键菜单'));
    await tester.pumpAndSettle();
    await showMenu(tester);
    await tester.tap(label('拷贝'));
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);

    await showMenu(tester);
    expect(label('拷贝'), findsOneWidget);
    await shortcut(tester, key: .keyC);
    expect(find.byType(Menu), findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS}));

  testWidgets('Ctrl+Alt+方向键支持多级历史，返回后进入新页面清空前进记录', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await navigate(tester, .arrowLeft);
    await navigate(tester, .arrowRight);
    expect(label('Base UI'), findsOneWidget);
    await tester.tap(label('按钮'));
    await tester.pumpAndSettle();
    await shortcut(tester);
    await back(tester, '当前计数');
    await navigate(tester, .arrowLeft);
    expect(label('Base UI'), findsOneWidget);
    await navigate(tester, .arrowRight);
    expect(label('当前计数'), findsOneWidget);
    await navigate(tester, .arrowRight);
    expect(label('快捷键测试'), findsOneWidget);
    await shortcut(tester);
    await navigate(tester, .arrowLeft);
    expect(label('当前计数'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
    await navigate(tester, .arrowRight);
    expect(label('当前计数'), findsOneWidget);
    await navigate(tester, .arrowLeft);
    await tester.tap(label('右键菜单'));
    await tester.pumpAndSettle();
    await navigate(tester, .arrowRight);
    expect(label('在此处右键单击或长按'), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS}));

  testWidgets('菜单后退和前进与全局按键共享可用状态和前进顺序', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(label('右键菜单'));
    await tester.pumpAndSettle();
    await showMenu(tester);
    MenuItem forward() => tester.widget<Menu>(find.byType(Menu)).items.firstWhere((item) => item.title == '前进');
    expect(label(AppShortcuts.backKey.label), findsOneWidget);
    expect(label(AppShortcuts.forwardKey.label), findsOneWidget);
    expect(forward().disabled, isTrue);
    await navigate(tester, .arrowRight);
    expect(find.byType(Menu), findsOneWidget);
    await tester.tap(label('打开测试页面'));
    await tester.pumpAndSettle();
    await back(tester, '右键菜单');
    await showMenu(tester);
    expect(forward().disabled, isFalse);
    await tester.tap(label('后退'));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
    await navigate(tester, .arrowRight);
    await showMenu(tester);
    await tester.tap(label('前进'));
    await tester.pumpAndSettle();
    await back(tester, '右键菜单');
    await showMenu(tester);
    await navigate(tester, .arrowRight);
    await back(tester, '右键菜单');
    await showMenu(tester);
    await navigate(tester, .arrowLeft);
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('编辑器持焦时也能跳转，返回后保留编辑内容', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label('编辑器')));
    await tester.tap(label('编辑器'));
    await tester.pumpAndSettle();
    await tester.tap(label('插入日期'));
    await tester.pumpAndSettle();
    final editor = tester.state<EditableState>(find.byType(Editable));
    expect(editor.focused, isTrue);
    final before = editor.text;
    await shortcut(tester);
    await back(tester, '编辑器');
    expect(editor.text, before);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
