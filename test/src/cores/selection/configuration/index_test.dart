import 'package:base_ui/src/cores/selection/configuration/index.dart'
    show ElSelectionBehavior, ElSelectionConfiguration;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _ToolbarOnly extends ElSelectionBehavior {
  const _ToolbarOnly();

  @override
  Widget? buildToolbar(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) =>
      const SizedBox(width: 80, height: 30);
}

class _VersionedBehavior extends _ToolbarOnly {
  const _VersionedBehavior(this.version);

  final int version;

  @override
  bool shouldNotify(covariant _VersionedBehavior oldDelegate) => version != oldDelegate.version;
}

class _GestureBehavior extends _ToolbarOnly {
  const _GestureBehavior();

  @override
  Duration resolveLongPressDelay(BuildContext context) => const Duration(milliseconds: 17);
}

void main() {
  testWidgets('copyWith 保留自定义交互策略，重新开启控件恢复平台显示策略', (tester) async {
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          const original = _GestureBehavior();
          final hidden = original.copyWith(handles: false, magnifier: false, toolbar: false);
          final restored = hidden.copyWith(handles: true, magnifier: true, toolbar: true);
          expect(hidden.resolveLongPressDelay(context), const Duration(milliseconds: 17));
          expect(restored.resolveShowHandles(context, editable: true), isTrue);
          expect(restored.resolveShowMagnifier(context, editable: true), isTrue);
          expect(restored.resolveShowToolbar(context, editable: true), isTrue);
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('自动滚动感应距离就近读取，关闭控件和连续覆写仍保留距离', (tester) async {
    const original = ElSelectionBehavior(verticalAutoScrollBeltExtent: 35, horizontalAutoScrollBeltExtent: 50);
    final hidden = original.copyWith(toolbar: false);
    final adjusted = hidden.copyWith(horizontalAutoScrollBeltExtent: 0);
    final distance = ValueNotifier<ElSelectionBehavior>(original);
    addTearDown(distance.dispose);
    final seen = <(double?, double?)>[];
    final consumer = Builder(
      builder: (context) {
        final behavior = ElSelectionConfiguration.of(context);
        seen.add((behavior.verticalAutoScrollBeltExtent, behavior.horizontalAutoScrollBeltExtent));
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(
      ValueListenableBuilder<ElSelectionBehavior>(
        valueListenable: distance,
        child: consumer,
        builder: (_, behavior, child) => ElSelectionConfiguration(behavior: behavior, child: child!),
      ),
    );
    expect(seen, [(35.0, 50.0)]);
    expect(hidden.verticalAutoScrollBeltExtent, 35);
    expect(hidden.horizontalAutoScrollBeltExtent, 50);
    distance.value = adjusted;
    await tester.pump();
    expect(seen.last, (35.0, 0.0));
    distance.value = adjusted.copyWith(verticalAutoScrollBeltExtent: 0);
    await tester.pump();
    expect(seen.last, (0.0, 0.0));
  });

  testWidgets('按行为类型与 shouldNotify 决定是否通知，复用实例不通知', (tester) async {
    final behavior = ValueNotifier<ElSelectionBehavior>(const _VersionedBehavior(0));
    addTearDown(behavior.dispose);
    var builds = 0;
    final consumer = Builder(
      builder: (context) {
        ElSelectionConfiguration.of(context);
        builds++;
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(
      ValueListenableBuilder<ElSelectionBehavior>(
        valueListenable: behavior,
        child: consumer,
        builder: (_, value, child) => ElSelectionConfiguration(behavior: value, child: child!),
      ),
    );
    expect(builds, 1);
    behavior.value = _VersionedBehavior(0);
    await tester.pump();
    expect(builds, 1);
    behavior.value = const _VersionedBehavior(1);
    await tester.pump();
    expect(builds, 2);
    // 类型变化必须通知，不能调用参数收窄为旧类型的 shouldNotify。
    behavior.value = const _ToolbarOnly();
    await tester.pump();
    expect(builds, 3);
    final configuration = ElSelectionConfiguration(behavior: behavior.value, child: consumer);
    expect(configuration.updateShouldNotify(configuration), isFalse);
  });

  testWidgets('copyWith 只关闭指定附属控件，连续覆盖可以恢复原实现', (tester) async {
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          const original = _ToolbarOnly();
          final hidden = original.copyWith(toolbar: false);
          final restored = hidden.copyWith(toolbar: true);
          expect(original.buildToolbar(context, const [], isAbove: true), isNotNull);
          expect(hidden.buildToolbar(context, const [], isAbove: true), isNull);
          expect(restored.buildToolbar(context, const [], isAbove: true), isNotNull);
          expect(hidden.buildContextMenu(context, const [], isAbove: true), isNull);
          final unchanged = hidden.copyWith();
          expect(
            ElSelectionConfiguration(
              behavior: unchanged,
              child: const SizedBox(),
            ).updateShouldNotify(ElSelectionConfiguration(behavior: hidden, child: const SizedBox())),
            isFalse,
          );
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('工具条和右键菜单支持分别覆写', (tester) async {
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          expect(ElSelectionConfiguration.maybeOf(context), isNull);
          expect(ElSelectionConfiguration.of(context).buildContextMenu(context, const [], isAbove: false), isNull);
          const controls = _ToolbarOnly();
          expect(controls.buildToolbar(context, const [], isAbove: true), isNotNull);
          expect(controls.buildContextMenu(context, const [], isAbove: true), isNull);
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('就近注入可随弹层捕获，并使用读取位置的样式上下文', (tester) async {
    const outer = ElSelectionBehavior();
    const inner = _ToolbarOnly();
    late Widget captured;
    late ElSelectionBehavior resolved;
    var fontSize = 0.0;
    await tester.pumpWidget(
      ElSelectionConfiguration(
        behavior: outer,
        child: DefaultTextStyle(
          style: const TextStyle(fontSize: 23),
          child: ElSelectionConfiguration(
            behavior: inner,
            child: Builder(
              builder: (context) {
                expect(ElSelectionConfiguration.of(context), same(inner));
                captured = InheritedTheme.captureAll(
                  context,
                  Builder(
                    builder: (context) {
                      resolved = ElSelectionConfiguration.of(context);
                      fontSize = DefaultTextStyle.of(context).style.fontSize!;
                      return const SizedBox.shrink();
                    },
                  ),
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(captured);
    expect(resolved, same(inner));
    expect(fontSize, 23);
  });

  testWidgets('行为变化会更新已订阅读取的宿主', (tester) async {
    final controls = ValueNotifier<ElSelectionBehavior>(const _ToolbarOnly());
    addTearDown(controls.dispose);
    late ElSelectionBehavior resolved;
    final consumer = Builder(
      builder: (context) {
        resolved = ElSelectionConfiguration.of(context);
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(
      ValueListenableBuilder<ElSelectionBehavior>(
        valueListenable: controls,
        child: consumer,
        builder: (_, value, child) => ElSelectionConfiguration(behavior: value, child: child!),
      ),
    );
    expect(resolved, isA<_ToolbarOnly>());
    controls.value = const ElSelectionBehavior();
    await tester.pump();
    expect(resolved, same(controls.value));
  });

  testWidgets('共用放大镜避开安全区和键盘，采样相对最终矩形换算', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(300, 400),
          padding: EdgeInsets.fromLTRB(10, 20, 10, 20),
          viewInsets: EdgeInsets.only(bottom: 180),
        ),
        child: Builder(
          builder: (context) {
            final info = MagnifierInfo(
              globalGesturePosition: const Offset(100, 110),
              caretRect: const Rect.fromLTWH(100, 100, 2, 20),
              currentLineBoundaries: const Rect.fromLTWH(0, 100, 300, 20),
              fieldBounds: const Rect.fromLTWH(0, 0, 300, 400),
            );
            final magnifier = ElSelectionBehavior.createMagnifier(
              context,
              info,
              size: const Size(100, 50),
              center: const Offset(400, 400),
              decoration: const MagnifierDecoration(),
            );
            expect(magnifier.rect, const Rect.fromLTWH(190, 170, 100, 50));
            final raw = magnifier.child as RawMagnifier;
            expect(raw.focalPointOffset + magnifier.rect.center, const Offset(100, 110));
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  });
}
