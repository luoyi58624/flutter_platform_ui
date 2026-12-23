import 'package:base_ui/base_ui.dart'
    show ElSelectionBehavior, ElSelectionConfiguration, ElSelectionMagnifier, ElDocsSelection, ElStyle, ElView;
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/behavior.dart';

const _cursorColor = Color(0xFF46505A);
const _customKey = ValueKey('custom-magnifier');

MagnifierInfo _info({Offset gesture = const Offset(250, 310)}) => MagnifierInfo(
  globalGesturePosition: gesture,
  caretRect: const Rect.fromLTWH(250, 300, 2, 20),
  currentLineBoundaries: const Rect.fromLTRB(20, 300, 780, 320),
  fieldBounds: const Rect.fromLTWH(20, 100, 760, 400),
);

class _CustomMagnifier extends ElSelectionBehavior {
  const _CustomMagnifier();

  @override
  ElSelectionMagnifier? buildMagnifier(BuildContext context, MagnifierInfo info, {required double animationValue}) => (
    child: const SizedBox(key: _customKey, width: 60, height: 30),
    rect: Rect.fromCenter(center: info.globalGesturePosition, width: 60, height: 30),
  );
}

Future<BuildContext> _context(WidgetTester tester, {ElSelectionBehavior? behavior}) async {
  late BuildContext result;
  Widget child = MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: DefaultSelectionStyle(
      cursorColor: _cursorColor,
      child: Builder(
        builder: (context) {
          result = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  if (behavior != null) child = ElSelectionConfiguration(behavior: behavior, child: child);
  // 默认绘制不安装 ElLocalizations，也不依赖完整应用或端侧组件库。
  await tester.pumpWidget(child);
  return result;
}

Widget _document() => ElSelectionConfiguration(
  behavior: const TestSelectionBehavior(),
  child: WidgetsApp(
    color: const Color(0xFFFFFFFF),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: const Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.all(80),
        child: ElDocsSelection(
          child: ElView(
            style: ElStyle(fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
            child: 'hello world again',
          ),
        ),
      ),
    ),
  ),
);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('${platform.name} 未注入时提供默认放大镜与正确采样坐标', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final context = await _context(tester);
      final behavior = ElSelectionConfiguration.of(context);
      final magnifier = behavior.buildMagnifier(context, _info(), animationValue: 1);
      expect(magnifier, isNotNull, reason: '未注入时应使用平台默认实现');
      final raw = magnifier!.child as RawMagnifier;
      expect(raw.focalPointOffset + magnifier.rect.center, const Offset(250, 310));
      expect(raw.decoration.opacity, 1);
      if (platform == TargetPlatform.android) {
        expect(raw.size, const Size(100, 48));
        expect(raw.magnificationScale, 1.25);
        expect(raw.decoration.shape, isA<StadiumBorder>());
        expect(magnifier.rect, const Rect.fromLTWH(200, 244, 100, 48));
      } else {
        expect(raw.size, const Size(80, 47.5));
        expect(raw.magnificationScale, 1);
        expect((raw.decoration.shape as RoundedRectangleBorder).side.color, _cursorColor);
        expect(magnifier.rect, const Rect.fromLTWH(210, 236.5, 80, 47.5));
      }
    });

    testWidgets('${platform.name} 自定义注入完全接管放大镜，局部关闭后可恢复', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const custom = _CustomMagnifier();
      final context = await _context(tester, behavior: custom);
      final resolved = ElSelectionConfiguration.of(context);
      expect(resolved, same(custom));
      expect(resolved.buildMagnifier(context, _info(), animationValue: 1)!.child.key, _customKey);
      final hidden = resolved.copyWith(magnifier: false);
      expect(hidden.buildMagnifier(context, _info(), animationValue: 1), isNull);
      final restored = hidden.copyWith(magnifier: true);
      expect(restored.buildMagnifier(context, _info(), animationValue: 1)!.child.key, _customKey);
    });

    testWidgets('${platform.name} 文档长按拖动显示默认放大镜，取消后卸载', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.pumpWidget(_document());
      expect(find.byType(RawMagnifier), findsNothing);
      final point = tester.getTopLeft(find.byType(ElView).first) + const Offset(130, 10);
      final gesture = await tester.startGesture(point);
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(RawMagnifier), findsOneWidget);
      await gesture.cancel();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(RawMagnifier), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('iOS 默认放大镜保留入场位移和超出行带隐藏规则', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final context = await _context(tester);
    final behavior = ElSelectionConfiguration.of(context);
    final start = behavior.buildMagnifier(context, _info(), animationValue: 0);
    final end = behavior.buildMagnifier(context, _info(), animationValue: 1);
    expect(start, isNotNull);
    expect(end, isNotNull);
    expect(start!.rect.top - end!.rect.top, 26);
    expect((start.child as RawMagnifier).decoration.opacity, 0);
    expect(behavior.buildMagnifier(context, _info(gesture: const Offset(250, 359)), animationValue: 1), isNull);
  });
}
