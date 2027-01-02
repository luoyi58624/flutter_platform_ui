import 'package:example/ripple_demo/page.dart';
import 'package:example/ripple_demo/ripple.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) {
    return WidgetsApp(
      color: const Color(0xffffffff),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      home: MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: DefaultTextStyle(
            style: const TextStyle(color: Color(0xff000000)),
            child: Center(child: SizedBox(width: 200, child: child)),
          ),
        ),
      ),
    );
  }

  testWidgets('opaque child 之上仍然会绘制波纹并触发点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Ripple(
          onTap: () => taps++,
          child: const ColoredBox(color: Color(0xff123456), child: SizedBox(width: 160, height: 48)),
        ),
      ),
    );

    final stack = tester.widget<Stack>(find.descendant(of: find.byType(Ripple), matching: find.byType(Stack)).first);
    expect(stack.children.first, isA<ColoredBox>());
    expect(stack.children.last, isA<Positioned>());
    expect(find.descendant(of: find.byType(Ripple), matching: find.byType(CustomPaint)), findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(find.byType(ColoredBox)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('RippleController 可以驱动外部热区', (tester) async {
    final controller = RippleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(Ripple(controller: controller, child: const SizedBox(width: 160, height: 48))));
    controller.down(const Offset(80, 24));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.binding.hasScheduledFrame, isTrue);
    controller.up();
    await tester.pumpAndSettle();
  });

  testWidgets('禁用时不触发点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Ripple(
          enabled: false,
          onTap: () => taps++,
          child: const SizedBox(width: 160, height: 48, child: ColoredBox(color: Color(0xff123456))),
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.byType(ColoredBox)));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('拖动超过阈值取消点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Ripple(
          onTap: () => taps++,
          child: const SizedBox(width: 160, height: 48, child: ColoredBox(color: Color(0xff123456))),
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.byType(ColoredBox)));
    await tester.pump();
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('演示页可以在现有 Navigator 中打开', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        home: const RippleDemoPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ripple'), findsOneWidget);
    expect(find.text('普通按钮'), findsOneWidget);
    expect(find.text('不透明 ColoredBox'), findsOneWidget);
  });

  testWidgets('演示页可以在深色和浅色之间切换', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        home: const RippleDemoPage(),
      ),
    );
    await tester.pumpAndSettle();
    final background = find.byKey(const ValueKey('ripple-demo-background'));
    expect(tester.widget<ColoredBox>(background).color, const Color(0xff0d1117));
    await tester.tap(find.byKey(const ValueKey('ripple-theme-switch')));
    await tester.pumpAndSettle();
    expect(tester.widget<ColoredBox>(background).color, const Color(0xfff4f6fb));
    await tester.tap(find.byKey(const ValueKey('ripple-theme-switch')));
    await tester.pumpAndSettle();
    expect(tester.widget<ColoredBox>(background).color, const Color(0xff0d1117));
  });

  testWidgets('可以切换到 M2 波纹对比模式', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        home: const RippleDemoPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('通用'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ripple-mode-switch')));
    await tester.pumpAndSettle();
    expect(find.text('M2'), findsOneWidget);
    expect(find.text('当前使用 android_ui 的真实 M2 波纹（对比模式）。'), findsOneWidget);
    expect(find.text('控制器 + 跟随'), findsNothing);
    await tester.tap(find.text('点击我'));
    await tester.pumpAndSettle();
    expect(find.text('激活 1 次'), findsOneWidget);
  });

  testWidgets('通用模式的控制器跟随可以工作', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        home: const RippleDemoPage(),
      ),
    );
    await tester.pumpAndSettle();
    final thumb = find.byType(CompositedTransformTarget);
    await tester.ensureVisible(thumb);
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(thumb);
    final gesture = await tester.startGesture(tester.getCenter(thumb));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(thumb).dx, greaterThan(before.dx));
  });
}
