import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/ui.dart';

import 'support/evidence.dart';
import 'support/labels.dart';
import 'support/projects.dart';

void main() {
  final cases = RegExp(Platform.environment['UI_CASES'] ?? '.');
  final windows = TargetPlatformVariant({TargetPlatform.windows});
  Finder at(String label) => find.byKey(Key(label));
  String text(WidgetTester t, String label) => t.widget<Text>(at(label)).data as String;
  const desktop = Size(1190, 710);
  for (final aero in [false, true]) {
    final name = aero ? 'win7' : 'win10';
    if (!cases.hasMatch(name)) continue;

    testWidgets('$name 从三级右键菜单转入文件菜单，退出后仍能操作原文件', (t) async {
      final root = await Evidence.mount(t, ProjectExample(win7: aero, dark: !aero), const Size(320, 760), scale: 1.5);
      final target = at('需求清单.xlsx');
      await t.tap(target, kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(text(t, 'status'), '需求清单.xlsx');
      final row = FocusManager.instance.primaryFocus;
      Future<void> key(LogicalKeyboardKey key) async {
        await t.sendKeyEvent(key);
        await t.pumpAndSettle();
      }

      await key(LogicalKeyboardKey.contextMenu);
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowRight);
      await key(LogicalKeyboardKey.arrowRight);
      expect(FocusManager.instance.primaryFocus, isNot(same(row)));
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyF);
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsOneWidget);
      await Evidence.save(t, root, '$name-handoff');
      await key(LogicalKeyboardKey.escape);
      await key(LogicalKeyboardKey.escape);
      expect(FocusManager.instance.primaryFocus, same(row));
      await key(LogicalKeyboardKey.delete);
      expect(text(t, 'count'), '12 个项目');
      await key(LogicalKeyboardKey.contextMenu);
      await key(LogicalKeyboardKey.delete);
      expect(text(t, 'count'), '11 个项目');
      expect(target, findsNothing);
      expect(t.takeException(), isNull);
    }, variant: windows);

    testWidgets('$name 窄屏三级菜单能逐级返回，并将命令交给原来选中的行', (t) async {
      final root = await Evidence.mount(t, ProjectExample(win7: aero), const Size(320, 760), scale: 1.5);
      final target = at('需求清单.xlsx');
      await t.tapAt(
        t.getTopLeft(target) + const Offset(155, 16),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await t.pumpAndSettle();
      expect(text(t, 'status'), '需求清单.xlsx');
      Future<void> key(LogicalKeyboardKey key) async {
        await t.sendKeyEvent(key);
        await t.pumpAndSettle();
      }

      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowRight);
      await key(LogicalKeyboardKey.arrowRight);
      await Evidence.save(t, root, '$name-grandchild');
      await key(LogicalKeyboardKey.arrowLeft);
      await key(LogicalKeyboardKey.escape);
      // 若左键或 Esc 错误地关闭了整组，此时 Delete 将无法送到根菜单。
      await key(LogicalKeyboardKey.delete);
      expect(text(t, 'count'), '11 个项目');
      expect(target, findsNothing);
      expect(t.takeException(), isNull);
    }, variant: windows);

    testWidgets('$name 右键级联、删除和撤销', (t) async {
      final root = await Evidence.mount(t, ProjectExample(win7: aero), desktop);
      expect(text(t, 'count'), '12 个项目');
      final bar = t.getRect(find.byType(WinMenuBar));
      expect(bar.left, 0);
      expect(bar.width, desktop.width);
      expect(t.getTopLeft(find.byKey(const ValueKey<Object>('文件(F)')).first).dx, lessThan(12));
      expect(t.getTopRight(at('search')).dx, desktop.width - 10);
      await Evidence.save(t, root, '$name-desktop');
      final target = at('需求清单.xlsx');
      await t.tapAt(
        t.getTopLeft(target) + const Offset(175, 16),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await t.pumpAndSettle();
      expect(text(t, 'status'), '需求清单.xlsx');
      expect(t.widget<WinContextMenu>(target).getItems!().where((item) => item.title == '删除'), hasLength(1));
      await Evidence.save(t, root, '$name-context');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      await Evidence.save(t, root, '$name-branch');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      await Evidence.save(t, root, '$name-sort');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await t.pumpAndSettle();
      expect(text(t, 'count'), '11 个项目');
      expect(target, findsNothing);
      await t.tap(at('undo'));
      await t.pumpAndSettle();
      expect(text(t, 'count'), '12 个项目');
      expect(target, findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: windows);
  }

  if (cases.hasMatch('switch')) {
    testWidgets('换肤不重置选择、紧凑模式和查询；Alt+F 进入菜单', (t) async {
      final root = await Evidence.mount(t, const ProjectExample(), desktop);
      final target = at('季度汇报.pptx');
      final height = t.getSize(target).height;
      await t.tap(target);
      await t.pumpAndSettle();
      await t.tap(at('compact'));
      await t.pumpAndSettle();
      expect(t.getSize(target).height, lessThan(height));
      await t.tap(at('win7'));
      await t.pumpAndSettle();
      expect((ComponentProvider.of(t.element(target)) as WinComponents).win7, isTrue);
      expect(text(t, 'status'), '季度汇报.pptx');
      await t.tap(at('search'));
      await t.pump();
      t.testTextInput.enterText('汇报');
      await t.pumpAndSettle();
      expect(text(t, 'count'), '1 个项目');
      await t.tap(at('win10'));
      await t.pumpAndSettle();
      expect((ComponentProvider.of(t.element(target)) as WinComponents).win7, isFalse);
      expect(t.widget<WinInput>(at('search')).value, '汇报');
      await t.tap(at('dark'));
      await t.pumpAndSettle();
      expect(ThemeModeProvider.isDark(t.element(target)), isTrue);
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyF);
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsOneWidget);
      await Evidence.save(t, root, 'win10-dark');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsNothing);
    }, variant: windows);
  }

  if (cases.hasMatch('resize')) {
    testWidgets('断点与大字下菜单栏可用，列宽不溢出', (t) async {
      final root = await Evidence.mount(t, const ProjectExample(), const Size(320, 640), scale: 1.3);
      for (final width in [320, 480, 640, 840, 1024]) {
        t.view.physicalSize = Size(width.toDouble(), 700);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'width=$width');
        expect(t.getSize(find.byType(WinMenuBar)).width, width);
        if (width == 320 || width == 840) await Evidence.save(t, root, 'win10-$width');
      }
      // 320 宽、1.5 倍文字下切换按钮最长，给标题和文件大小单位留出独立空间。
      t.view.physicalSize = const Size(320, 760);
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      await t.pumpAndSettle();
      final size = t.getRect(DeskLabels.text('126 KB'));
      expect(size.width, greaterThan(64));
      expect(t.getRect(DeskLabels.text('大小')).right, closeTo(size.right, 1));
      expect(DeskLabels.text('文档').hitTestable(), findsOneWidget);
      await t.tap(at('swap'));
      await t.pumpAndSettle();
      expect(t.getRect(DeskLabels.text('126 KB')).width, size.width);
      expect(t.getSize(DeskLabels.text('文档')).width, greaterThan(0));
      await Evidence.save(t, root, 'win7-320-large');
      expect(t.takeException(), isNull);
    }, variant: windows);
  }

  if (cases.hasMatch('phone')) {
    testWidgets('窄屏切换、弹出菜单与新建', (t) async {
      final key = await Evidence.mount(t, const ProjectExample(), const Size(360, 760), scale: 1.15);
      await t.tap(at('swap'));
      await t.pumpAndSettle();
      expect((ComponentProvider.of(t.element(at('swap'))) as WinComponents).win7, isTrue);
      await t.tap(at('new'));
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsOneWidget);
      await Evidence.save(t, key, 'win7-phone');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(text(t, 'count'), '13 个项目');
      expect(t.takeException(), isNull);
    }, variant: windows);
  }
}
