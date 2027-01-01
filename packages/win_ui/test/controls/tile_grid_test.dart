import 'dart:math';

import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';

void main() {
  Widget stage(Widget child, {double width = 326, bool rtl = false, bool dark = false}) {
    Components.instance = const WinComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        builder: (context, _) => Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: ThemeModeProvider(
            data: ThemeModeData(brightness: dark ? .dark : .light),
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: width, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('小磁贴填补宽磁贴旁空位，镜像只改变列方向；重排及调整大小保留元素', (t) async {
    final key = GlobalKey();
    Widget view({bool rtl = false, bool large = false}) => stage(
      WinTileGrid(
        items: [
          WinTileItem(
            size: .wide,
            child: SizedBox(key: key),
          ),
          WinTileItem(
            size: large ? .large : .medium,
            child: const SizedBox(key: ValueKey('b')),
          ),
          const WinTileItem(
            size: .small,
            child: SizedBox(key: ValueKey('c')),
          ),
        ],
      ),
      rtl: rtl,
    );
    await t.pumpWidget(view());
    final element = key.currentContext;
    Rect rect(Key k) => t.getRect(find.byKey(k)).shift(-t.getTopLeft(find.byType(WinTileGrid)));
    expect(rect(key), const Rect.fromLTWH(0, 0, 216, 106));
    expect(rect(const ValueKey('b')), const Rect.fromLTWH(220, 0, 106, 106));
    expect(rect(const ValueKey('c')), const Rect.fromLTWH(0, 110, 51, 51));
    await t.pumpWidget(view(large: true));
    expect(rect(const ValueKey('b')), const Rect.fromLTWH(0, 110, 216, 216));
    expect(rect(const ValueKey('c')), const Rect.fromLTWH(220, 0, 51, 51));
    await t.pumpWidget(view(large: true, rtl: true));
    expect(rect(const ValueKey('b')), const Rect.fromLTWH(110, 110, 216, 216));
    expect(rect(const ValueKey('c')), const Rect.fromLTWH(55, 0, 51, 51));
    expect(key.currentContext, same(element));
  });

  testWidgets('不同网格、间距和磁贴尺寸的随机组合均无重叠、无越界', (t) async {
    final random = Random(9217);
    for (var sample = 0; sample < 28; sample++) {
      final gap = random.nextDouble() * 8;
      final items = [
        for (var i = 0; i < 15; i++)
          WinTileItem(
            size: WinTileSize.values[random.nextInt(4)],
            child: SizedBox(key: ValueKey(i)),
          ),
      ];
      final columns = 4 + random.nextInt(15);
      final width = 78 + random.nextDouble() * 423;
      await t.pumpWidget(
        stage(
          WinTileGrid(items: items, columns: columns, spacing: gap),
          width: width,
        ),
      );
      final actualGap = min(gap, width / columns);
      final all = t.getRect(find.byType(WinTileGrid)).inflate(.001);
      final previous = <Rect>[];
      for (var i = 0; i < items.length; i++) {
        final r = t.getRect(find.byKey(ValueKey(i)));
        expect(all.contains(r.topLeft) && all.contains(r.bottomRight), true);
        expect(previous.any((other) => other.overlaps(r)), false);
        expect(
          previous.any((other) => other.overlaps(r.inflate(actualGap - .001))),
          false,
          reason: '$sample, $i, $r, $actualGap',
        );
        previous.add(r);
      }
    }
  });

  testWidgets('快速操作分开命令和开关语义，受控更新、键盘、窄尺寸和禁用', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var hits = 0;
    Widget view({bool enabled = true, bool? value, double height = 66, double width = 82}) => stage(
      SizedBox(
        height: height,
        child: WinQuickAction(
          label: '夜间模式',
          icon: .moon,
          value: value,
          focusNode: focus,
          onPressed: enabled ? () => hits++ : null,
        ),
      ),
      dark: true,
      width: width,
      rtl: true,
    );
    await t.pumpWidget(view(value: false));
    final item = find.byType(WinQuickAction);
    expect(t.getSize(item), const Size(82, 66));
    expect(find.winText('夜间模式'), findsOne);
    expect(t.getTopRight(find.byType(WinIcon)).dx, t.getTopRight(item).dx - 8);
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(hits, 1);
    expect(t.widget<WinQuickAction>(item).value, isFalse);
    await t.pumpWidget(view(value: true, width: 38, height: 40));
    expect(find.winText('夜间模式'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.toggled == true), findsOne);
    final command = t.widget<WinCommandButton>(find.byType(WinCommandButton));
    expect(command.semanticLabel, '夜间模式');
    expect(command.tooltip, '夜间模式');
    // 开关状态与可激活的命令应属于同一个读屏节点。
    final status = find.semantics.byLabel('夜间模式').evaluate().single.getSemanticsData();
    expect(status.label, '夜间模式');
    expect(status.flagsCollection.isToggled.toBoolOrNull(), true);
    await t.tap(item);
    await t.pumpAndSettle();
    expect(hits, 2);
    await t.pumpWidget(view(enabled: false));
    expect(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.toggled != null), findsNothing);
    await t.tap(item);
    expect(hits, 2);
  });

  testWidgets('小磁贴保留读屏标签和键盘，正常尺寸显示角标与题注，禁用不可点击', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var hits = 0;
    Widget view(WinTileSize size, {bool enabled = true}) => stage(
      WinTileGrid(
        items: [
          WinTileItem(
            size: size,
            child: WinTileButton(
              label: '日历',
              focusNode: focus,
              onPressed: enabled ? () => hits++ : null,
              image: const ColoredBox(color: Color(0xff305090)),
              badge: const Text('1'),
              child: const WinIcon(.calendar),
            ),
          ),
        ],
      ),
      dark: true,
    );
    await t.pumpWidget(view(.small));
    expect(find.winText('日历'), findsNothing);
    expect(find.winText('1'), findsNothing);
    expect(t.widget<WinCommandButton>(find.byType(WinCommandButton)).semanticLabel, '日历');
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(hits, 1);
    await t.pumpWidget(view(.large, enabled: false));
    await t.pumpAndSettle();
    expect(find.winText('日历'), findsOne);
    expect(find.winText('1'), findsOne);
    final name = t.getSemantics(find.byType(WinCommandButton)).getSemanticsData().label;
    expect(RegExp('日历').allMatches(name), hasLength(1), reason: name);
    expect(name, contains('1'));
    await t.tap(find.byType(WinTileButton));
    expect(hits, 1);
  });
}
