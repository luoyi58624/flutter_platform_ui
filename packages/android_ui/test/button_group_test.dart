import 'dart:ui' as ui;

import 'package:android_ui/src/core.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder row(Object child) => find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.child == child);
  final lines = find.descendant(
    of: find.byWidgetPredicate((w) => w is AndroidButtonGroup),
    matching: find.byWidgetPredicate((widget) {
      // 波纹也会穿透，但分隔线直接包住一块纯色叶子。
      if (widget case IgnorePointer(ignoring: true, child: Div(child: null, :final style))) {
        return style?.bgColor != null;
      }
      return false;
    }),
  );
  List<Color> seams(WidgetTester tester) => [
    for (final line in tester.widgetList<IgnorePointer>(lines)) (line.child! as Div).style!.bgColor!,
  ];

  testWidgets('同一份按钮主题决定组内排版、首尾圆角、外框和共用边', (tester) async {
    const ink = Color(0xff914025);
    const theme = Style(
      minHeight: 46,
      borderRadius: .all(.circular(12)),
      fontSize: 17,
      iconSize: 20,
      border: .all(borderWidth: 3, borderColor: ink),
    );
    await tester.pumpWidget(
      AndroidTestHost.build(
        const Div(
          style: .new(vars: {Tokens.button: theme}),
          child: Column(
            mainAxisSize: .min,
            children: [
              Button(variant: .outline, child: 'Save'),
              AndroidButtonGroup<int>.multi(
                items: [
                  .new(value: 1, child: 'A'),
                  .new(value: 2, child: 'B'),
                  .new(value: 3, child: Icons.add),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(Button)).height, 46);
    expect(tester.getSize(row('A')).height, 46);
    final first = tester.widget<Div>(row('A')).style!;
    expect(first.fontSize, 17);
    expect(first.iconSize, 20);
    expect(tester.widget<Div>(row(Icons.add)).style!.iconSize, 20);
    expect(first.borderRadius, const BorderRadius.horizontal(left: .circular(12)));
    expect(tester.widget<Div>(row('B')).style!.borderRadius, BorderRadius.zero);
    expect(first.border!.borderTop.borderWidth, 3);
    expect(tester.getSize(lines.first).width, 3);
    expect(seams(tester), [ink, ink]);
  });

  testWidgets('普通 36 高/64 最小宽，图标 48 宽/24 大小，整组 6 圆角裁剪', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButtonGroup<int>(
          items: [
            ButtonGroupItem(value: 0, child: 'A'),
            ButtonGroupItem(value: 1, child: 'B'),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(AndroidButtonGroup<int>)), Size(128, 36));
    final style = tester.widget<Div>(row('A')).style!;
    expect((style.fontSize, style.fontWeight), (14, FontWeight.w500));
    final outer = tester
        .widgetList<Div>(find.descendant(of: find.byType(AndroidButtonGroup<int>), matching: find.byType(Div)))
        .firstWhere((w) => w.style?.borderRadius == BorderRadius.circular(6));
    expect(outer.style!.clipBehavior, Clip.antiAlias);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButtonGroup<int>(
          axis: .vertical,
          items: [
            ButtonGroupItem(value: 0, child: Icons.content_copy, semanticLabel: 'Copy'),
            ButtonGroupItem(value: 1, child: Icons.content_paste, semanticLabel: 'Paste'),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(AndroidButtonGroup<int>)), Size(48, 72));
    expect(tester.widget<Div>(row(Icons.content_copy)).style!.iconSize, 24);
    expect(tester.widget<Div>(row(Icons.content_copy)).semantics!.properties.label, 'Copy');
  });

  testWidgets('混排内容对齐外框，首项重排或隐藏边线保留正文、焦点与波纹', (tester) async {
    const marker = ValueKey('content');
    Widget scene(List<int> order, {double width = 1}) => AndroidTestHost.build(
      Div(
        style: .new(
          vars: {Tokens.button: Style(border: .all(borderWidth: width, borderColor: null))},
        ),
        child: AndroidButtonGroup<int>(
          autofocus: true,
          items: [
            for (final value in order)
              ButtonGroupItem(
                value: value,
                child: value == 0
                    ? StatefulBuilder(key: marker, builder: (_, _) => const SizedBox(width: 16, height: 56))
                    : 'Item $value',
              ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(scene([0, 1, 2]));
    await tester.pumpAndSettle();
    final content = tester.state(find.byKey(marker));
    final control = find.ancestor(
      of: find.byKey(marker),
      matching: find.byWidgetPredicate((w) => w is Div && w.focusNode != null),
    );
    final focus = tester.widget<Div>(control).focusNode!;
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.getSize(row('Item 1')).height, 56);
    expect(tester.getSize(row('Item 2')).height, 56);
    expect(tester.getSize(lines.first).height, 54);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    final waves = find.descendant(
      of: find.ancestor(of: control, matching: find.byType(Stack)).first,
      matching: find.byWidgetPredicate(
        (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
      ),
    );
    final wave = tester.element(waves);
    for (final width in [1.0, 0.0, 2.0]) {
      await tester.pumpWidget(scene([1, 0, 2], width: width));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.element(waves), same(wave));
      expect(tester.state(find.byKey(marker)), same(content));
      expect(tester.widget<Div>(control).focusNode, same(focus));
      expect(focus.hasPrimaryFocus, isTrue);
      expect(seams(tester), hasLength(width == 0 ? 0 : 2));
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(waves, findsNothing);
  });

  testWidgets('首尾描边沿四个外角弯曲，横排、竖排、RTL 和单项都没有断口', (tester) async {
    const items = [
      ButtonGroupItem(value: 0, child: 'A'),
      ButtonGroupItem(value: 1, child: 'B'),
      ButtonGroupItem(value: 2, child: 'C'),
    ];
    final key = GlobalKey();
    for (final (axis, direction, count) in [
      (Axis.horizontal, TextDirection.ltr, 3),
      (Axis.horizontal, TextDirection.rtl, 3),
      (Axis.vertical, TextDirection.ltr, 3),
      (Axis.horizontal, TextDirection.ltr, 1),
    ]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          RepaintBoundary(
            key: key,
            child: Div(
              style: const .new(bgColor: .new(0xffffffff)),
              child: AndroidButtonGroup<int>(axis: axis, items: items.take(count).toList()),
            ),
          ),
          direction: direction,
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      // 默认半径 6、线宽 1。在三倍分辨率下取距圆心约 16.3 像素的弧中点，
      // 这里既不在外层裁剪边缘，也不与直线描边相交。
      final samples = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 3);
        try {
          final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          return [
            for (final x in [6, image.width - 7])
              for (final y in [6, image.height - 7]) pixels.getUint8(4 * (y * image.width + x)),
          ];
        } finally {
          image.dispose();
        }
      });
      expect(samples, everyElement(lessThan(100)), reason: '$axis / $direction / $count');
    }
  });

  testWidgets('实例方向圆角覆盖主题，中间项和相邻共用边保持直角', (tester) async {
    const radius = BorderRadiusDirectional.only(
      topStart: Radius.circular(8),
      bottomStart: Radius.circular(10),
      topEnd: Radius.circular(12),
      bottomEnd: Radius.circular(14),
    );
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButtonGroup<int>(
          style: const Style(borderRadius: radius),
          items: const [
            ButtonGroupItem(value: 0, child: 'A'),
            ButtonGroupItem(value: 1, child: 'B'),
            ButtonGroupItem(value: 2, child: 'C'),
          ],
        ),
        direction: .rtl,
      ),
    );
    BorderRadiusGeometry? corners(String label) => tester.widget<Div>(row(label)).style!.borderRadius;
    expect(corners('A'), BorderRadius.only(topRight: radius.topStart, bottomRight: radius.bottomStart));
    expect(corners('B'), BorderRadius.zero);
    expect(corners('C'), BorderRadius.only(topLeft: radius.topEnd, bottomLeft: radius.bottomEnd));
  });

  testWidgets('选中主色与 8% 背景，共用边优先选中/可用项，两侧禁用才淡化', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButtonGroup<int>.single(
          value: 0,
          block: true,
          items: [
            ButtonGroupItem(value: 0, child: 'A'),
            ButtonGroupItem(value: 1, child: 'B', disabled: true),
            ButtonGroupItem(value: 2, child: 'C', disabled: true),
          ],
        ),
      ),
    );
    final vars = Div.of(tester.element(row('A')));
    final style = tester.widget<Div>(row('A')).style!;
    expect(style.color, vars.primary);
    expect(style.bgColor, vars.primary.withValues(alpha: .08));
    final lineColors = seams(tester);
    expect(lineColors.first, vars.primary);
    expect(lineColors.last, const Color(0xffe0e0e0));
    expect(tester.getSize(row('A')).height, 44);
    expect(tester.getSize(row('A')).width, closeTo(800 / 3, .01));
  });

  testWidgets('RTL 外边与竖向共享线正确，主题零线宽移除接缝，禁用行无激活或波纹', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButtonGroup<int>(
          items: [
            ButtonGroupItem(value: 0, child: 'A', disabled: true, onPressed: () => calls++),
            ButtonGroupItem(value: 1, child: 'B', onPressed: () => calls++),
          ],
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    final first = tester.widget<Div>(row('A')).style!.border!;
    expect(first.borderRight.borderWidth, 1);
    expect(first.borderLeft.borderWidth, 0);
    expect(tester.getCenter(row('A')).dx, greaterThan(tester.getCenter(row('B')).dx));
    final ink = Div.of(tester.element(row('B'))).currentColor;
    expect(seams(tester), [ink]);
    await tester.tapAt(tester.getCenter(row('A')));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(row('B'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(
            vars: {
              Tokens.button: Style(
                minHeight: 40,
                borderRadius: .all(.circular(10)),
                border: .all(borderWidth: 0, borderColor: null),
              ),
            },
          ),
          child: AndroidButtonGroup<int>(
            axis: .vertical,
            items: [
              ButtonGroupItem(value: 0, child: 'A'),
              ButtonGroupItem(value: 1, child: 'B'),
            ],
          ),
        ),
      ),
    );
    expect(seams(tester), isEmpty);
    expect(tester.getSize(row('A')).height, 40);
  });

  testWidgets('窄屏双倍字号等分保持有界，多选沿用基础选择并实时绘制共用边', (tester) async {
    final selected = ValueNotifier<List<String>>(['mail']);
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 240,
            child: AndroidButtonGroup<String>.multi(
              block: true,
              modelValues: selected,
              items: [
                for (final value in ['mail', 'chat', 'push']) ButtonGroupItem(value: value, child: value),
              ],
            ),
          ),
        ),
        direction: .rtl,
      ),
    );
    expect(tester.getSize(row('mail')).width, 80);
    await tester.tap(row('chat'));
    await tester.pumpAndSettle();
    expect(selected.value, ['mail', 'chat']);
    expect(tester.widget<Div>(row('chat')).selected, true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('非铺满组在窄栏和大字下完整保留首尾操作与热区', (tester) async {
    for (final direction in TextDirection.values) {
      final calls = <String>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 216,
              child: AndroidButtonGroup<String>(
                items: [
                  for (final label in ['左移', '居中', '右移'])
                    ButtonGroupItem(value: label, child: label, onPressed: () => calls.add(label)),
                ],
              ),
            ),
          ),
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull);
      final bounds = tester.getRect(find.byType(AndroidButtonGroup<String>));
      for (final label in ['左移', '居中', '右移']) {
        final rect = tester.getRect(row(label));
        expect(bounds.intersect(rect), rect);
        await tester.tap(row(label));
        await tester.pumpAndSettle();
      }
      expect(calls, ['左移', '居中', '右移']);
    }
  });

  testWidgets('桌面鼠标可识别操作按钮；禁用项不进入悬停态', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        const AndroidButtonGroup<int>(
          items: [
            ButtonGroupItem(value: 1, child: 'Ready'),
            ButtonGroupItem(value: 2, child: 'Locked', disabled: true),
          ],
        ),
      ),
    );
    final active = tester.renderObject<RenderDiv>(row('Ready'));
    final locked = tester.renderObject<RenderDiv>(row('Locked'));
    expect(active.cursor, SystemMouseCursors.click);
    expect(locked.cursor, SystemMouseCursors.forbidden);
    final background = active.committedResolvedStyle.box.bgColor;
    final disabled = locked.committedResolvedStyle.box.bgColor;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(row('Ready')));
    await tester.pump();
    final hover = find.descendant(
      of: find.ancestor(of: row('Ready'), matching: find.byType(Stack)).first,
      matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor?.a == .04),
    );
    expect(hover, findsOneWidget);
    expect(active.committedResolvedStyle.box.bgColor, background);
    await mouse.moveTo(tester.getCenter(row('Locked')));
    await tester.pump();
    expect(active.committedResolvedStyle.box.bgColor, background);
    expect(hover, findsNothing);
    expect(locked.committedResolvedStyle.box.bgColor, disabled);
    await mouse.removePointer();
  });

  testWidgets('RTL 单选方向键仅移焦并跳过禁用，回车和空格各自只提交一次', (tester) async {
    final changes = <int?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButtonGroup<int>.single(
          autofocus: true,
          value: 0,
          onChanged: changes.add,
          items: const [
            ButtonGroupItem(value: 0, child: 'A'),
            ButtonGroupItem(value: 1, child: 'B', disabled: true),
            ButtonGroupItem(value: 2, child: 'C'),
          ],
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('C')).focusNode!.hasPrimaryFocus, isTrue);
    expect(changes, isEmpty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(changes, [2]);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('A')).focusNode!.hasPrimaryFocus, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(changes, [2]);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(changes, [2, 0]);
  });
}
