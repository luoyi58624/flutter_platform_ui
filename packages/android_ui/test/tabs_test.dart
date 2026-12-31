import 'dart:ui' show SemanticsRole;

import 'package:android_ui/src/core.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Finder row(String text) =>
      find.byWidgetPredicate((w) => w is Div && w.child == text && w.semantics?.properties.role == SemanticsRole.tab);
  final tabs = [
    TabItem(value: 1, label: 'A', child: AndroidProgress(value: 42)),
    TabItem(value: 2, label: 'B', child: AndroidProgress(value: 2)),
    TabItem(value: 3, label: 'C', disabled: true),
  ];

  testWidgets('48 高、14/500/1.25 字样，激活后更新旧版进度内容', (tester) async {
    await tester.pumpWidget(AndroidTestHost.build(SizedBox(width: 360, child: AndroidTabs<int>(tabs: tabs))));
    expect(tester.getSize(row('A')), Size(120, 48));
    final style = tester.widget<Div>(row('A')).style!;
    final vars = Div.of(tester.element(row('A')));
    expect((style.fontSize, style.fontWeight, style.letterSpacing), (14, FontWeight.w500, 1.25));
    expect(style.padding, EdgeInsets.symmetric(horizontal: 16));
    expect(style.color, vars.primary);
    expect(style.border, isNull, reason: '指示线由整栏共享，不再给选中项单独画边框');
    expect(tester.widget<AndroidProgress>(find.byType(AndroidProgress)).value, 42);
    await tester.tap(label('B'));
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidProgress>(find.byType(AndroidProgress)).value, 2);
    expect(tester.widget<Div>(row('A')).selected, isFalse);
    expect(tester.widget<Div>(row('B')).selected, true);
  });

  for (final version in AndroidVersion.values) {
    testWidgets('${version.name} 一条指示线连续滑动，实测宽高、颜色和中间帧', (tester) async {
      final active = ValueNotifier<int?>(1);
      addTearDown(active.dispose);
      final frame = GlobalKey();
      await tester.pumpWidget(
        AndroidTestHost.build(
          RepaintBoundary(
            key: frame,
            child: SizedBox(
              width: 360,
              child: AndroidTabs<int>(
                modelValue: active,
                tabs: const [
                  .new(value: 1, label: 'A'),
                  .new(value: 2, label: 'B'),
                  .new(value: 3, label: 'C'),
                ],
              ),
            ),
          ),
          components: AndroidComponents(version: version),
        ),
      );
      final primary = Div.of(tester.element(row('A'))).primary.toARGB32();
      final layer = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
      Future<Rect> line() async => (await tester.runAsync(() async {
        final image = await layer.toImage();
        final pixels = (await image.toByteData())!;
        image.dispose();
        final rgba = (primary & 0xffffff) << 8 | 255;
        final xs = [
          for (var x = 0; x < 360; x++)
            if (pixels.getUint32(4 * (47 * 360 + x)) == rgba) x,
        ];
        expect(xs, isNotEmpty);
        expect(xs, hasLength(xs.last - xs.first + 1), reason: '不能只给两个标题分别画下边框');
        var top = 47;
        while (pixels.getUint32(4 * ((top - 1) * 360 + xs[xs.length ~/ 2])) == rgba) {
          top--;
        }
        return Rect.fromLTRB(xs.first.toDouble(), top.toDouble(), xs.last + 1.0, 48);
      }))!;

      final first = await line();
      expect(first.center.dx, 60);
      expect(first.height, version == .m2 ? 2 : 3);
      // M3 两侧圆弧最边上的像素可被抗锯齿混色，只计完全覆盖的主色像素。
      expect(first.width, version == .m2 ? equals(120) : inInclusiveRange(58, 60));
      active.value = 3;
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      expect((await line()).center.dx, inExclusiveRange(60, 300));
      await tester.pumpAndSettle();
      expect(await line(), first.shift(const .new(240, 0)));
    });
  }

  testWidgets('触摸按下和松开时只有波纹，不在最短按压时长结束时闪动整块底色', (tester) async {
    await tester.pumpWidget(AndroidTestHost.build(SizedBox(width: 360, child: AndroidTabs<int>(tabs: tabs))));
    final target = row('B');
    final waves = find.descendant(
      of: find.ancestor(of: target, matching: find.byType(Stack)).first,
      matching: find.byWidgetPredicate(
        (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump();
    for (final duration in [50, 49, 2]) {
      await tester.pump(Duration(milliseconds: duration));
      final color = tester.renderObject<RenderDiv>(target).committedResolvedStyle.box.bgColor;
      expect(color?.a ?? 0, 0);
      expect(waves, findsOneWidget);
      if (duration == 50) await gesture.up();
    }
    await tester.pumpAndSettle();
    expect(waves, findsNothing);
    expect(tester.widget<Div>(target).selected, isTrue);

    // 只移除默认按压色，不屏蔽调用者主动声明的局部变体。
    const custom = Color(0xff234567);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 360,
          child: AndroidTabs<int>(
            tabs: tabs,
            tabStyle: const .new(onTap: .new(bgColor: custom)),
          ),
        ),
      ),
    );
    expect(tester.widget<Div>(target).style!.onTap!.bgColor, custom);
  });

  testWidgets('明暗主题下默认禁用与未选中前景分别为 38% 和 60%', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(width: 360, child: AndroidTabs<int>(tabs: tabs)),
          brightness: dark ? .dark : .light,
        ),
      );
      final vars = Div.of(tester.element(find.byType(AndroidTabs<int>)));
      final inactive = tester.widget<Div>(row('B')).style!;
      expect(inactive.color, vars.currentColor.withValues(alpha: .60));
      expect(inactive.fontSize, 14);
      final disabled = tester.renderObject<RenderDiv>(row('C')).committedResolvedStyle;
      expect(disabled.textStyle.color, vars.currentColor.withValues(alpha: .38));
      expect(disabled.box.opacity, 1);
      expect(tester.widget<Div>(row('C')).semantics!.properties.onTap, isNull);
    }
  });

  testWidgets('显式页签样式替换品牌外观，不改变选择和禁用行为', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 360,
          child: AndroidTabs<int>(tabs: tabs, tabStyle: const .new(fontSize: 16)),
        ),
      ),
    );
    final style = tester.widget<Div>(row('B')).style!;
    expect(style.fontSize, 16);
    expect(style.color, isNull);
    expect(style.padding, isNull);
    expect(style.border, isNull);
    expect(style.onDisabled, isNull);
    await tester.tap(row('B'));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('B')).selected, isTrue);
    expect(tester.widget<Div>(row('C')).semantics!.properties.onTap, isNull);
  });

  testWidgets('宽屏每项不超 264，窄屏不低于 90，RTL 键盘可揭示并激活末项', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(SizedBox(width: 700, child: AndroidTabs<int>(tabs: tabs.take(2).toList()))),
    );
    expect(tester.getSize(row('A')).width, 264);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 240,
          child: AndroidTabs<int>(
            autofocus: true,
            tabs: [
              for (var i = 0; i < 7; i++)
                TabItem(
                  value: i,
                  label: 'Tab $i',
                  child: Div(child: 'page $i'),
                ),
            ],
          ),
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(row('Tab 0')).width, greaterThanOrEqualTo(90));
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(row('Tab 6').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(label('page 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('双倍字号窄屏无溢出且内容状态保留', (tester) async {
    final input = GlobalKey<InputState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 240,
            child: AndroidTabs<int>(
              tabs: [
                TabItem(
                  value: 1,
                  label: '账户资料',
                  child: AndroidInput(key: input, value: 'draft'),
                ),
                TabItem(value: 2, label: '通知设置', child: AndroidSwitch()),
              ],
            ),
          ),
        ),
      ),
    );
    final state = input.currentState!;
    state.insertText('!');
    await tester.tap(row('通知设置'));
    await tester.pumpAndSettle();
    await tester.tap(row('账户资料'));
    await tester.pumpAndSettle();
    expect(input.currentState, same(state));
    expect(state.text, 'draft!');
    expect(tester.takeException(), isNull);
  });
}
