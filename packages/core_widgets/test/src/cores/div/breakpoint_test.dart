import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';

void main() {
  void setWindow(WidgetTester tester, double width) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  testWidgets('容器作用域连续改宽只在所读阈值变化时重建', (tester) async {
    setWindow(tester, 1600);
    var smBuilds = 0;
    var mdBuilds = 0;
    var configBuilds = 0;
    var width = 800.0;
    late StateSetter resize;
    final child = Column(
      children: [
        Builder(
          builder: (context) {
            smBuilds++;
            expect(context.sm, width <= 640);
            return const TestBox(width: 0, height: 0);
          },
        ),
        Builder(
          builder: (context) {
            mdBuilds++;
            expect(context.md, width <= 1024);
            return const TestBox(width: 0, height: 0);
          },
        ),
        Builder(
          builder: (context) {
            configBuilds++;
            context.breakpoint;
            return const TestBox(width: 0, height: 0);
          },
        ),
      ],
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          resize = setState;
          return TestFrame(
            child: TestBox(
              width: width,
              child: BreakpointProvider.container(child: child),
            ),
          );
        },
      ),
    );
    for (final next in [790.0, 720.0, 650.0, 641.0]) {
      resize(() => width = next);
      await tester.pump();
    }
    expect((smBuilds, mdBuilds, configBuilds), (1, 1, 1));

    resize(() => width = 640);
    await tester.pump();
    expect((smBuilds, mdBuilds, configBuilds), (2, 1, 1));

    resize(() => width = 500);
    await tester.pump();
    expect((smBuilds, mdBuilds, configBuilds), (2, 1, 1));

    resize(() => width = 641);
    await tester.pump();
    expect((smBuilds, mdBuilds, configBuilds), (3, 1, 1));

    resize(() => width = 1100);
    await tester.pump();
    expect((smBuilds, mdBuilds, configBuilds), (3, 2, 1), reason: '跨过 md 不应通知只读 sm 的消费者。');

    resize(() => width = 1024);
    await tester.pump();
    expect((smBuilds, mdBuilds, configBuilds), (3, 3, 1));
  });

  testWidgets('根作用域按窗口宽度判断，跨档才通知读者', (tester) async {
    setWindow(tester, 800);
    var builds = 0;
    var sm = false;
    await tester.pumpWidget(
      BreakpointProvider(
        child: Builder(
          builder: (context) {
            builds++;
            sm = context.sm;
            return const TestBox(width: 0, height: 0);
          },
        ),
      ),
    );
    expect((builds, sm), (1, false));

    tester.view.physicalSize = const Size(700, 1000);
    await tester.pump();
    expect((builds, sm), (1, false));

    tester.view.physicalSize = const Size(600, 1000);
    await tester.pump();
    expect((builds, sm), (2, true));
  });

  testWidgets('没有作用域时按窗口宽度和默认上界判断', (tester) async {
    setWindow(tester, 600);
    final seen = <(bool, bool)>[];
    BreakpointData? data;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          seen.add((context.xs, context.sm));
          data = context.breakpoint;
          return const TestBox(width: 0, height: 0);
        },
      ),
    );
    expect(seen, [(false, true)]);
    expect(data, const BreakpointData());

    tester.view.physicalSize = const Size(300, 1000);
    await tester.pump();
    expect(seen.last, (true, true));
  });

  testWidgets('修改配置只通知目标判断确实变化的断点读者', (tester) async {
    var sm = 640.0;
    var builds = 0;
    var configBuilds = 0;
    late StateSetter update;
    final child = Column(
      children: [
        Builder(
          builder: (context) {
            builds++;
            expect(context.sm, 500 <= sm);
            expect(context.isMobile, context.sm);
            return const TestBox(width: 0, height: 0);
          },
        ),
        Builder(
          builder: (context) {
            configBuilds++;
            expect(context.breakpoint.sm, sm);
            return const TestBox(width: 0, height: 0);
          },
        ),
      ],
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return TestFrame(
            child: TestBox(
              width: 500,
              child: BreakpointProvider.container(
                data: BreakpointData(sm: sm),
                child: child,
              ),
            ),
          );
        },
      ),
    );
    update(() => sm = 700);
    await tester.pump();
    expect((builds, configBuilds), (1, 2));
    update(() => sm = 499);
    await tester.pump();
    expect((builds, configBuilds), (2, 3));
    update(() => sm = 500);
    await tester.pump();
    expect((builds, configBuilds), (3, 4));
  });

  testWidgets('matchOf 一次订阅多个档位，只在其中档位变化时通知', (tester) async {
    setWindow(tester, 2600);
    var width = 1100.0;
    var builds = 0;
    var bits = -1;
    late StateSetter resize;
    final child = Builder(
      builder: (context) {
        builds++;
        bits = BreakpointProvider.matchOf(context, BreakpointProvider.smBit | BreakpointProvider.mdBit);
        return const TestBox(width: 0, height: 0);
      },
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          resize = setState;
          return TestFrame(
            child: TestBox(
              width: width,
              child: BreakpointProvider.container(child: child),
            ),
          );
        },
      ),
    );
    expect((builds, bits), (1, 0), reason: '命中位只包含订阅的档位。');

    resize(() => width = 2000);
    await tester.pump();
    expect((builds, bits), (1, 0), reason: '跨过未订阅的 lg 不通知。');

    resize(() => width = 1000);
    await tester.pump();
    expect((builds, bits), (2, BreakpointProvider.mdBit));

    resize(() => width = 600);
    await tester.pump();
    expect((builds, bits), (3, BreakpointProvider.smBit | BreakpointProvider.mdBit));

    resize(() => width = 300);
    await tester.pump();
    expect((builds, bits), (3, BreakpointProvider.smBit | BreakpointProvider.mdBit), reason: '跨过未订阅的 xs 不通知。');
  });

  testWidgets('嵌套作用域沿用容器宽度，未声明配置时沿用祖先配置', (tester) async {
    setWindow(tester, 1000);
    var containerWidth = 650.0;
    var inherited = (sm: false, config: 0.0);
    var nestedSm = false;
    late StateSetter resize;
    final child = Column(
      children: [
        Builder(
          builder: (context) {
            inherited = (sm: context.sm, config: context.breakpoint.sm);
            return const TestBox(width: 0, height: 0);
          },
        ),
        BreakpointProvider(
          data: const BreakpointData(sm: 400),
          child: Builder(
            builder: (context) {
              nestedSm = context.sm;
              return const TestBox(width: 0, height: 0);
            },
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          resize = setState;
          return BreakpointProvider(
            data: const BreakpointData(sm: 700),
            child: TestFrame(
              child: TestBox(
                width: containerWidth,
                child: BreakpointProvider.container(child: child),
              ),
            ),
          );
        },
      ),
    );
    expect(inherited, (sm: true, config: 700.0));
    expect(nestedSm, isFalse, reason: '嵌套作用域按容器宽度 650 判断，而不是窗口宽度。');

    resize(() => containerWidth = 380);
    await tester.pump();
    expect(nestedSm, isTrue);
  });

  testWidgets('断点读取最近作用域的整组配置', (tester) async {
    await tester.pumpWidget(
      BreakpointProvider(
        data: const BreakpointData(sm: 700, md: 1100),
        child: BreakpointProvider(
          data: const BreakpointData(sm: 600),
          child: Builder(
            builder: (context) {
              expect(context.breakpoint.sm, 600);
              expect(context.breakpoint.md, 1024);
              expect(context.breakpoint.xs, 320);
              return const TestBox(width: 0, height: 0);
            },
          ),
        ),
      ),
    );
  });

  testWidgets('等价断点配置不通知，只重建读取配置的消费者', (tester) async {
    var breakpointBuilds = 0;
    var unrelatedBuilds = 0;
    var sm = 640.0;
    late StateSetter update;
    final child = Column(
      children: [
        Builder(
          builder: (context) {
            breakpointBuilds++;
            context.breakpoint;
            return const TestBox(width: 0, height: 0);
          },
        ),
        Builder(
          builder: (_) {
            unrelatedBuilds++;
            return const TestBox(width: 0, height: 0);
          },
        ),
      ],
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return BreakpointProvider(
            data: BreakpointData(sm: sm),
            child: child,
          );
        },
      ),
    );
    expect((breakpointBuilds, unrelatedBuilds), (1, 1));

    update(() {});
    await tester.pump();
    expect((breakpointBuilds, unrelatedBuilds), (1, 1));

    update(() => sm = 700);
    await tester.pump();
    expect((breakpointBuilds, unrelatedBuilds), (2, 1));
  });

  testWidgets('外层断点变化不重建读取内层作用域的后代', (tester) async {
    var sm = 640.0;
    var md = 1024.0;
    var builds = 0;
    late StateSetter update;
    final inner = BreakpointProvider(
      data: const BreakpointData(sm: 700),
      child: Builder(
        builder: (context) {
          builds++;
          expect(context.breakpoint.sm, 700);
          expect(context.breakpoint.md, 1024);
          return const TestBox(width: 0, height: 0);
        },
      ),
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return BreakpointProvider(
            data: BreakpointData(sm: sm, md: md),
            child: inner,
          );
        },
      ),
    );
    update(() => sm = 600);
    await tester.pump();
    expect(builds, 1);

    update(() => md = 1100);
    await tester.pump();
    expect(builds, 1);
  });

  testWidgets('普通断点配置不参与主题捕获', (tester) async {
    late Widget captured;
    await tester.pumpWidget(
      BreakpointProvider(
        data: const BreakpointData(sm: 700),
        child: Builder(
          builder: (context) {
            captured = InheritedTheme.captureAll(
              context,
              Builder(
                builder: (context) {
                  expect(context.breakpoint.sm, 640);
                  return const TestBox(width: 0, height: 0);
                },
              ),
            );
            return const TestBox(width: 0, height: 0);
          },
        ),
      ),
    );
    await tester.pumpWidget(captured);
    expect(tester.takeException(), isNull);
  });
}
