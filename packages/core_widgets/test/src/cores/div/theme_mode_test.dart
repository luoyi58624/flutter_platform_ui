import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';

void main() {
  testWidgets('空配置跟随平台，明暗切换标记只保留一帧', (tester) async {
    final changes = <bool>[];
    late BuildContext reader;
    final scope = ThemeModeProvider(
      data: const ThemeModeData(),
      child: Builder(
        builder: (context) {
          reader = context;
          final data = ThemeModeProvider.maybeOf(context)!;
          expect(data.duration, Duration.zero);
          expect(data.curve, Curves.linear);
          changes.add(ThemeModeProvider.switchingOf(context) != null);
          return const TestBox();
        },
      ),
    );
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(platformBrightness: brightness),
          child: scope,
        ),
      );
      expect(ThemeModeProvider.isDark(reader), brightness == Brightness.dark);
      expect(ThemeModeProvider.switchingOf(reader), isNull);
    }
    expect(changes, [false, true]);
  });

  testWidgets('嵌套配置逐项继承，覆盖明暗后仅更新过渡不会触发切换', (tester) async {
    final durations = <int?>[];
    final inner = ThemeModeProvider(
      data: const ThemeModeData(brightness: .dark),
      child: Builder(
        builder: (context) {
          final data = ThemeModeProvider.maybeOf(context)!;
          expect(data.brightness, Brightness.dark);
          expect(data.curve, Curves.easeIn);
          expect(ThemeModeProvider.switchingOf(context), isNull);
          durations.add(data.duration?.inMilliseconds);
          return const TestBox();
        },
      ),
    );
    for (final ms in [100, 100, 200]) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: ThemeModeData(
            brightness: .light,
            duration: Duration(milliseconds: ms),
            curve: Curves.easeIn,
          ),
          child: inner,
        ),
      );
    }
    expect(durations, [100, 200]);
  });

  testWidgets('根作用域补齐默认过渡，没有作用域时返回 null', (tester) async {
    ThemeModeData? root;
    ThemeModeData? none = const ThemeModeData(brightness: .light, duration: .zero, curve: Curves.linear);
    await tester.pumpWidget(
      Column(
        children: [
          ThemeModeProvider(
            data: ThemeModeData(brightness: .dark),
            child: Builder(
              builder: (context) {
                root = ThemeModeProvider.maybeOf(context);
                return const TestBox(width: 0, height: 0);
              },
            ),
          ),
          Builder(
            builder: (context) {
              none = ThemeModeProvider.maybeOf(context);
              return const TestBox(width: 0, height: 0);
            },
          ),
        ],
      ),
    );
    expect(root, const ThemeModeData(brightness: .dark, duration: .zero, curve: Curves.linear));
    expect(none, isNull);
  });

  testWidgets('isDark 优先读取作用域，没有作用域时跟随平台明暗', (tester) async {
    final values = <String, bool>{};
    Widget probe(String name) => Builder(
      builder: (context) {
        values[name] = ThemeModeProvider.isDark(context);
        return const TestBox(width: 0, height: 0);
      },
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(platformBrightness: .dark),
        child: Column(
          children: [
            probe('platform'),
            ThemeModeProvider(
              data: ThemeModeData(brightness: .light),
              child: probe('scope'),
            ),
          ],
        ),
      ),
    );
    expect(values, {'platform': true, 'scope': false});
  });

  testWidgets('嵌套作用域沿用祖先过渡，显式声明的字段覆盖祖先', (tester) async {
    ThemeModeData? data;
    await tester.pumpWidget(
      ThemeModeProvider(
        data: ThemeModeData(brightness: .dark, curve: Curves.easeIn),
        child: ThemeModeProvider(
          data: ThemeModeData(brightness: .light, duration: const Duration(milliseconds: 350)),
          child: ThemeModeProvider(
            data: ThemeModeData(brightness: .dark),
            child: Builder(
              builder: (context) {
                data = ThemeModeProvider.maybeOf(context);
                return const TestBox(width: 0, height: 0);
              },
            ),
          ),
        ),
      ),
    );
    expect(data, const ThemeModeData(brightness: .dark, duration: Duration(milliseconds: 350), curve: Curves.easeIn));
  });

  testWidgets('祖先过渡变化穿过嵌套作用域，最终配置未变的读者不重建', (tester) async {
    var brightness = Brightness.light;
    var duration = const Duration(milliseconds: 200);
    var inheritedBuilds = 0;
    var explicitBuilds = 0;
    ThemeModeData? inherited;
    late StateSetter update;
    final child = Column(
      children: [
        ThemeModeProvider(
          data: ThemeModeData(brightness: .dark),
          child: Builder(
            builder: (context) {
              inheritedBuilds++;
              inherited = ThemeModeProvider.maybeOf(context);
              return const TestBox(width: 0, height: 0);
            },
          ),
        ),
        ThemeModeProvider(
          data: ThemeModeData(brightness: .dark, duration: const Duration(milliseconds: 100), curve: Curves.easeOut),
          child: Builder(
            builder: (context) {
              explicitBuilds++;
              ThemeModeProvider.maybeOf(context);
              return const TestBox(width: 0, height: 0);
            },
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return ThemeModeProvider(
            data: ThemeModeData(brightness: brightness, duration: duration),
            child: child,
          );
        },
      ),
    );
    expect((inheritedBuilds, explicitBuilds), (1, 1));

    update(() {});
    await tester.pump();
    expect((inheritedBuilds, explicitBuilds), (1, 1), reason: '等价配置不通知读者。');

    update(() => brightness = .dark);
    await tester.pump();
    expect((inheritedBuilds, explicitBuilds), (1, 1), reason: '内层自行声明明暗，祖先切换不改变其最终配置。');

    update(() => duration = const Duration(milliseconds: 350));
    await tester.pump();
    expect((inheritedBuilds, explicitBuilds), (2, 1));
    expect(inherited?.duration, const Duration(milliseconds: 350));
  });

  testWidgets('切换明暗的当帧提供切换配置，帧末清除且不登记依赖', (tester) async {
    var brightness = Brightness.light;
    var duration = const Duration(milliseconds: 300);
    final tick = ValueNotifier(0);
    addTearDown(tick.dispose);
    final signalKey = GlobalKey();
    final dependentSeen = <ThemeModeData?>[];
    final passiveSeen = <ThemeModeData?>[];
    var signalOnlyBuilds = 0;
    late StateSetter update;
    final child = Column(
      children: [
        Builder(
          builder: (context) {
            ThemeModeProvider.maybeOf(context);
            dependentSeen.add(ThemeModeProvider.switchingOf(context));
            return const TestBox(width: 0, height: 0);
          },
        ),
        ValueListenableBuilder<int>(
          valueListenable: tick,
          builder: (context, _, _) {
            passiveSeen.add(ThemeModeProvider.switchingOf(context));
            return const TestBox(width: 0, height: 0);
          },
        ),
        Builder(
          key: signalKey,
          builder: (context) {
            signalOnlyBuilds++;
            ThemeModeProvider.switchingOf(context);
            return const TestBox(width: 0, height: 0);
          },
        ),
      ],
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return ThemeModeProvider(
            data: ThemeModeData(brightness: brightness, duration: duration, curve: Curves.easeIn),
            child: child,
          );
        },
      ),
    );
    expect(dependentSeen, [null], reason: '首次挂载不算切换。');
    expect(passiveSeen, [null]);

    update(() => brightness = .dark);
    tick.value++;
    await tester.pump();
    const switching = ThemeModeData(brightness: .dark, duration: Duration(milliseconds: 300), curve: Curves.easeIn);
    expect(dependentSeen, [null, switching]);
    expect(passiveSeen, [null, switching], reason: '未订阅明暗的组件在切换帧内重建也能读到过渡。');
    expect(signalOnlyBuilds, 1, reason: '读取切换信号不登记依赖。');
    expect(ThemeModeProvider.switchingOf(tester.element(find.byKey(signalKey))), isNull, reason: '帧末清除切换标记。');

    tick.value++;
    await tester.pump();
    expect(passiveSeen.last, isNull);

    update(() => duration = const Duration(milliseconds: 500));
    tick.value++;
    await tester.pump();
    expect(dependentSeen.length, 3, reason: '过渡参数变化仍通知读者。');
    expect(dependentSeen.last, isNull, reason: '只修改过渡参数不算切换。');
    expect(passiveSeen.last, isNull);
  });

  testWidgets('捕获到浮层时保留补齐后的配置', (tester) async {
    late Widget captured;
    ThemeModeData? data;
    await tester.pumpWidget(
      ThemeModeProvider(
        data: ThemeModeData(brightness: .light, duration: const Duration(milliseconds: 300), curve: Curves.easeIn),
        child: ThemeModeProvider(
          data: ThemeModeData(brightness: .dark),
          child: Builder(
            builder: (context) {
              captured = InheritedTheme.captureAll(
                context,
                Builder(
                  builder: (context) {
                    data = ThemeModeProvider.maybeOf(context);
                    return const TestBox(width: 0, height: 0);
                  },
                ),
              );
              return const TestBox(width: 0, height: 0);
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      ThemeModeProvider(
        data: ThemeModeData(brightness: .light),
        child: captured,
      ),
    );
    expect(data, const ThemeModeData(brightness: .dark, duration: Duration(milliseconds: 300), curve: Curves.easeIn));
  });
}
