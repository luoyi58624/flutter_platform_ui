import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  testWidgets('设置导航磁贴的图标和标题位置固定，点击空白处与键盘命令都只激活一次', (t) async {
    var hits = 0;
    Widget tile({bool compact = false}) => WinStage.build(
      WinNavigationTile(
        title: '系统',
        description: '显示、声音、通知、电源',
        icon: const WinIcon(.laptop, size: 32),
        onPressed: () => hits++,
        autofocus: true,
      ),
      fluent: true,
      width: compact ? 132 : 270,
      rtl: compact,
      dark: compact,
      scale: compact ? 2 : 1,
    );
    await t.pumpWidget(tile());
    await t.pumpAndSettle();
    final rect = t.getRect(find.byType(WinNavigationTile));
    expect(t.getTopLeft(find.byType(WinIcon)) - rect.topLeft, const Offset(24, 20));
    expect(t.getTopLeft(find.winText('系统')) - rect.topLeft, const Offset(74, 20));
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    await t.tapAt(rect.bottomRight - const Offset(7, 8));
    await t.pumpAndSettle();
    expect(hits, 2);
    await t.pumpWidget(tile(compact: true));
    await t.pumpAndSettle();
    expect(find.byType(WinIcon), findsNothing);
    expect(t.getSize(find.byType(WinNavigationTile)).height, greaterThan(rect.height));
    await t.tap(find.winText('系统'));
    await t.pumpAndSettle();
    expect(hits, 3);
  });

  testWidgets('文字链接保留链接语义，任意换行可点，禁用后移除激活动作', (t) async {
    var hits = 0;
    const text = '了解如何保护 Windows 设备与应用';
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget link({bool disabled = false}) => WinStage.build(
      WinHyperlink(text, leading: const WinIcon(.help), onPressed: disabled ? null : () => hits++, focusNode: focus),
      width: 150,
      fluent: true,
      scale: 1.4,
    );
    await t.pumpWidget(link());
    await t.pumpAndSettle();
    final semantics = t.getSemantics(find.byType(WinHyperlink));
    expect(semantics.flagsCollection.isLink, isTrue);
    expect(semantics.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
    final rect = t.getRect(find.byType(WinHyperlink));
    expect(rect.height, greaterThan(48));
    await t.tapAt(rect.bottomLeft + const Offset(40, -10));
    await t.pumpAndSettle();
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.space);
    await t.pumpAndSettle();
    expect(hits, 2);
    await t.pumpWidget(link(disabled: true));
    await t.pumpAndSettle();
    await t.tapAt(rect.center);
    await t.pumpAndSettle();
    expect(hits, 2);
    expect(t.getSemantics(find.byType(WinHyperlink)).getSemanticsData().hasAction(ui.SemanticsAction.tap), isFalse);
  });
}
