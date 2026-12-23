import 'package:base_ui/base_ui.dart' show ElSelectionBehavior, ElSelectionHandle, ElSelectionMagnifier;
import 'package:base_ui/src/cores/selection/configuration/binding/magnifier.dart' show SelectionMagnifier;
import 'package:base_ui/src/cores/selection/configuration/binding/toolbar.dart' show SelectionToolbar;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyControls extends ElSelectionBehavior {
  const _EmptyControls();

  @override
  Duration get magnifierDuration => const Duration(milliseconds: 150);

  @override
  ElSelectionHandle? buildHandle(BuildContext context, TextSelectionHandleType type, double lineHeight, Color color) =>
      null;

  @override
  Widget? buildToolbar(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) => null;

  @override
  ElSelectionMagnifier? buildMagnifier(BuildContext context, MagnifierInfo info, {required double animationValue}) =>
      null;
}

class _VisibleControls extends _EmptyControls {
  const _VisibleControls();

  @override
  Duration get magnifierMovementDuration => const Duration(milliseconds: 100);

  @override
  ElSelectionMagnifier? buildMagnifier(BuildContext context, MagnifierInfo info, {required double animationValue}) => (
    child: const SizedBox(key: ValueKey('magnifier'), width: 40, height: 20),
    rect: Rect.fromCenter(center: info.globalGesturePosition, width: 40, height: 20),
  );
}

MagnifierInfo _info(double y) => MagnifierInfo(
  globalGesturePosition: Offset(100, y),
  caretRect: Rect.fromLTWH(100, y, 2, 20),
  currentLineBoundaries: Rect.fromLTWH(0, y, 300, 20),
  fieldBounds: const Rect.fromLTWH(0, 0, 300, 600),
);

void main() {
  testWidgets('拖动期间关闭放大镜立即清除动画，重新启用从最新位置出现', (tester) async {
    final value = ValueNotifier<(bool, double)>((true, 100));
    addTearDown(value.dispose);
    Rect? lastRect;
    await tester.pumpWidget(
      ValueListenableBuilder<(bool, double)>(
        valueListenable: value,
        builder: (_, value, _) => SelectionMagnifier(
          info: _info(value.$2),
          behavior: value.$1 ? const _VisibleControls() : const _EmptyControls(),
          builder: (_, magnifier) {
            lastRect = magnifier?.rect;
            return magnifier?.child ?? const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(find.byKey(const ValueKey('magnifier')), findsOneWidget);
    value.value = (true, 200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    value.value = (false, 300);
    await tester.pump();
    expect(lastRect, isNull);
    expect(find.byKey(const ValueKey('magnifier')), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
    value.value = (true, 400);
    await tester.pump();
    expect(lastRect!.center.dy, 400);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('显式空实现不创建句柄、放大镜和工具条', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: Builder(
          builder: (context) {
            const controls = _EmptyControls();
            expect(controls.buildHandle(context, TextSelectionHandleType.left, 20, const Color(0xFF000000)), isNull);
            expect(controls.buildMagnifier(context, _info(100), animationValue: 1), isNull);
            expect(controls.buildToolbar(context, [ContextMenuButtonItem(onPressed: () {})], isAbove: true), isNull);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  });

  testWidgets('工具条返回空时不查询系统动作也不等待查询计时器', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var queries = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.processText, (call) async {
      queries++;
      return <String, String>{};
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.processText, null));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SelectionToolbar(
          behavior: const _EmptyControls(),
          items: [ContextMenuButtonItem(onPressed: () {})],
          content: (text: 'selection', dismiss: () {}, replace: null),
          positionBuilder: (_, child, _) => child,
        ),
      ),
    );
    expect(queries, 0);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('放大镜返回空时不运行进退场及位置跟随动画', (tester) async {
    final info = ValueNotifier<MagnifierInfo?>(_info(100));
    addTearDown(info.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder<MagnifierInfo?>(
        valueListenable: info,
        builder: (_, value, _) => SelectionMagnifier(
          info: value,
          behavior: const _EmptyControls(),
          builder: (_, magnifier) {
            expect(magnifier, isNull);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(tester.binding.transientCallbackCount, 0);
    info.value = _info(200);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
