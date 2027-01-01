import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  testWidgets('经典分组的搜索与命令独立于标题，点击正文不折叠，窄窗保留工具', (t) async {
    final open = ValueNotifier(false);
    final focus = FocusNode();
    addTearDown(open.dispose);
    addTearDown(focus.dispose);
    var count = 0;
    for (final compact in [false, true]) {
      await t.pumpWidget(
        WinStage.build(
          ValueListenableBuilder(
            valueListenable: open,
            builder: (_, value, child) => WinExpander.panel(
              title: '进程',
              focusNode: focus,
              expanded: value,
              onChanged: (v) => open.value = v,
              tools: WinCommandButton(style: const .new(height: 24), onPressed: () => count++, child: const Text('搜索')),
              child: const Text('进程列表'),
            ),
          ),
          width: compact ? 196 : 518,
          scale: compact ? 1.6 : 1,
          dark: compact,
        ),
      );
      await t.pumpAndSettle();
      final delta = t.getCenter(find.winText('搜索')).dy - t.getCenter(find.winText('进程')).dy;
      expect(delta, compact ? greaterThan(18) : closeTo(0, 1));
      await t.tap(find.winText('搜索'));
      await t.pumpAndSettle();
      expect(open.value, isFalse);
      expect(count, compact ? 2 : 1);
      await t.tap(find.winText('进程'));
      await t.pumpAndSettle();
      expect(find.winText('进程列表'), findsOneWidget);
      await t.tap(find.winText('进程列表'), warnIfMissed: false);
      expect(open.value, isTrue);
      focus.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(open.value, isFalse);
    }
  });

  for (final rtl in [false, true]) {
    testWidgets('展开行标题支持 Enter 和方向键，正文命令不触发折叠 RTL=$rtl', (t) async {
      final open = ValueNotifier(false);
      final focus = FocusNode();
      addTearDown(open.dispose);
      addTearDown(focus.dispose);
      var commands = 0;
      final next = rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight;
      final prev = rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;
      await t.pumpWidget(
        WinStage.build(
          ValueListenableBuilder(
            valueListenable: open,
            builder: (_, expanded, child) => WinExpander(
              title: '蓝牙耳机',
              description: '已连接',
              detail: '电量 86%',
              leading: const WinIcon(.headset),
              focusNode: focus,
              expanded: expanded,
              onChanged: (on) => open.value = on,
              child: Button(onTap: (_) => commands++, child: '断开连接'),
            ),
          ),
          width: 410,
          rtl: rtl,
          fluent: true,
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(Button), findsNothing);
      focus.requestFocus();
      await t.pump();
      await t.sendKeyEvent(next);
      await t.pumpAndSettle();
      expect(open.value, isTrue);
      await t.sendKeyEvent(prev);
      await t.pumpAndSettle();
      expect(open.value, isFalse);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      await t.tap(find.byType(Button));
      await t.pumpAndSettle();
      expect(commands, 1);
      expect(open.value, isTrue);
      await t.tap(find.winText('蓝牙耳机'));
      await t.pumpAndSettle();
      expect(open.value, isFalse);
      expect(find.byType(Button), findsNothing);
    });
  }

  testWidgets('小宽度与大字号下附注换行且只读标题不接受输入', (t) async {
    await t.pumpWidget(
      WinStage.build(
        const SingleChildScrollView(
          child: WinExpander(
            title: 'WLAN',
            leading: WinIcon(.wifi),
            detail: '已连接，安全',
            onChanged: null,
            expanded: false,
            child: Text('未挂载'),
          ),
        ),
        scale: 2,
        dark: true,
        width: 128,
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.winText('WLAN'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.winText('已连接，安全')).dy, greaterThan(t.getTopLeft(find.winText('WLAN')).dy));
    expect(find.winText('未挂载'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
