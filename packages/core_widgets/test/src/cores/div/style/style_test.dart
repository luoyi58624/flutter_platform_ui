import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Codec, ImageFilter;

import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/style/engin/bit_mask.dart';
import 'package:core_widgets/src/cores/div/style/engin/builder.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/painting.dart' as flutter show BoxShadow, LinearGradient;
import 'package:flutter/rendering.dart' hide Border, BorderSide, BorderStyle, BoxShadow, LinearGradient;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/div_test_api.dart';
import '../support/el_test_app.dart';

Widget _semanticsFreeApp(Widget child) => ElTestApp(
  home: ElTestScaffold(
    body: TestFrame(child: ExcludeSemantics(child: child)),
  ),
);

class _FakeImageProvider extends ImageProvider<_FakeImageProvider> {
  const _FakeImageProvider();
  @override
  Future<_FakeImageProvider> obtainKey(ImageConfiguration configuration) async {
    return this;
  }

  @override
  ImageStreamCompleter loadImage(_FakeImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: Completer<Codec>().future, // 永远 pending
      scale: 1,
    );
  }
}

class _OvalClipper extends CustomClipper<Path> {
  const _OvalClipper();
  @override
  Path getClip(Size size) => Path()..addOval(Offset.zero & size);
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _RectClipper extends CustomClipper<Path> {
  const _RectClipper();
  @override
  Path getClip(Size size) => Path()..addRect(Offset.zero & size);
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TogglingClipper extends CustomClipper<Path> {
  _TogglingClipper() : this._(ChangeNotifier());

  _TogglingClipper._(this.notifier) : super(reclip: notifier);

  bool _showFull = false;
  int clipCount = 0;
  final ChangeNotifier notifier;

  bool get showFull => _showFull;
  set showFull(bool value) {
    if (_showFull == value) return;
    _showFull = value;
    notifier.notifyListeners();
  }

  @override
  Path getClip(Size size) {
    clipCount++;
    final width = _showFull ? size.width : size.width / 2;
    return Path()..addRect(Rect.fromLTWH(0, 0, width, size.height));
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Debug 期跑 assert 应触发 AssertionError；release 走静默兜底（此测试
/// 只在 debug 期运行有意义）。
void _expectDebugAssert(void Function() action) {
  if (kReleaseMode) return; // release 无 assert
  expect(action, throwsAssertionError);
}

void main() {
  group('盒模型字段', () {
    RenderDiv findRender(WidgetTester tester) => tester.renderObjectList<RenderDiv>(find.byType(Div)).first;

    group('盒字段的继承和刷新规则', () {
      test('所有 13 个新字段都属 Box group', () {
        const newBox = <TransitionField>[
          TransitionField.padding,
          TransitionField.margin,
          TransitionField.border,
          TransitionField.borderRadius,
          TransitionField.boxShadow,
          TransitionField.minWidth,
          TransitionField.maxWidth,
          TransitionField.minHeight,
          TransitionField.maxHeight,
          TransitionField.opacity,
          TransitionField.transform,
          TransitionField.transformOrigin,
          TransitionField.clipBehavior,
        ];
        for (final f in newBox) {
          expect(FieldMask.has(boxGroupMask, f.index), isTrue, reason: f.name);
          expect(f.isInherited, isFalse, reason: '${f.name} 应非继承');
        }
      });

      test('layout-only：padding / margin / minWidth / maxWidth / minHeight / maxHeight', () {
        const layoutOnly = <TransitionField>[
          TransitionField.padding,
          TransitionField.margin,
          TransitionField.minWidth,
          TransitionField.maxWidth,
          TransitionField.minHeight,
          TransitionField.maxHeight,
        ];
        for (final f in layoutOnly) {
          expect(f.affectsLayout, isTrue, reason: '${f.name} 应是 layout');
          expect(f.affectsPaint, isFalse, reason: '${f.name} 不应 paint');
          expect(f.isInherited, isFalse, reason: '${f.name} 不应 inherit');
        }
      });

      test('paint-only：borderRadius / boxShadow / opacity / transform / transformOrigin / clipBehavior', () {
        const paintOnly = <TransitionField>[
          TransitionField.borderRadius,
          TransitionField.boxShadow,
          TransitionField.opacity,
          TransitionField.transform,
          TransitionField.transformOrigin,
          TransitionField.clipBehavior,
        ];
        for (final f in paintOnly) {
          expect(f.affectsPaint, isTrue, reason: '${f.name} 应 paint');
          expect(f.affectsLayout, isFalse, reason: '${f.name} 不应 layout');
        }
      });

      test('连续字段非 discrete：border / opacity / min-max / padding / margin / borderRadius', () {
        const continuous = <TransitionField>[
          TransitionField.border,
          TransitionField.opacity,
          TransitionField.minWidth,
          TransitionField.maxWidth,
          TransitionField.minHeight,
          TransitionField.maxHeight,
          TransitionField.padding,
          TransitionField.margin,
          TransitionField.borderRadius,
        ];
        for (final f in continuous) {
          expect(f.isDiscrete, isFalse, reason: '${f.name} 应可 lerp');
        }
      });

      test('transform 可连续插值', () {
        const spec = TransitionField.transform;
        expect(spec.isDiscrete, isFalse);
        expect(spec.lerp, same(FieldLerp.transform));
      });

      test('border 使用 Border.lerp', () {
        const spec = TransitionField.border;
        expect(spec.isDiscrete, isFalse);
        expect(spec.lerp, same(FieldLerp.border));
      });

      test('聚合类型：boxShadow 可 lerp，clipBehavior step 切换', () {
        expect(TransitionField.boxShadow.isDiscrete, isFalse);
        expect(TransitionField.boxShadow.lerp, same(FieldLerp.boxShadows));

        const discrete = <TransitionField>[TransitionField.clipBehavior];
        for (final f in discrete) {
          expect(f.isDiscrete, isTrue, reason: '${f.name} 应 step 切换');
        }
      });
    });

    group('cascade 端到端写入', () {
      testWidgets('padding / margin 写入 box', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(padding: .all(8), margin: .symmetric(horizontal: 4, vertical: 12)),
            ),
          ),
        );
        final box = findRender(tester).committedResolvedStyle.box;
        expect(box.padding, const EdgeInsets.all(8));
        expect(box.margin, const EdgeInsets.symmetric(horizontal: 4, vertical: 12));
      });

      test('Style.copyWith 允许混用 Flutter 外阴影与 Div 内阴影', () {
        const outer = flutter.BoxShadow(blurRadius: 4);
        const inner = BoxShadow(inset: true, spreadRadius: 1);
        final style = const Style().copyWith(boxShadow: <flutter.BoxShadow>[outer, inner]);

        expect(style.boxShadow, [outer, inner]);
        expect((style.boxShadow!.last as BoxShadow).inset, isTrue);
      });

      testWidgets('boxShadow 列表保留顺序', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(
                boxShadow: [
                  flutter.BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2)),
                  flutter.BoxShadow(color: Color(0x0A000000), blurRadius: 20, offset: Offset(0, 8)),
                ],
              ),
            ),
          ),
        );
        final shadows = findRender(tester).committedResolvedStyle.box.boxShadow;
        expect(shadows, hasLength(2));
        expect(shadows![0].blurRadius, 8);
        expect(shadows[1].blurRadius, 20);
      });

      testWidgets('min/max 几何约束写入', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(const Div(style: Style(minWidth: 100, maxWidth: 300, minHeight: 40, maxHeight: 80))),
        );
        final box = findRender(tester).committedResolvedStyle.box;
        expect(box.minWidth, const Dimension.pixels(100));
        expect(box.maxWidth, const Dimension.pixels(300));
        expect(box.minHeight, const Dimension.pixels(40));
        expect(box.maxHeight, const Dimension.pixels(80));
      });

      testWidgets('opacity / transformOrigin / clipBehavior 写入', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(opacity: 0.5, transformOrigin: Alignment.center, clipBehavior: Clip.hardEdge),
            ),
          ),
        );
        final box = findRender(tester).committedResolvedStyle.box;
        expect(box.opacity, 0.5);
        expect(box.transformOrigin, Alignment.center);
        expect(box.clipBehavior, Clip.hardEdge);
      });

      testWidgets('transform scale 写入', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(transform: .scale(1.5)),
              child: Text('x'),
            ),
          ),
        );
        final box = findRender(tester).committedResolvedStyle.box;
        expect(box.transform, const Transform.scale(1.5));
        expect(box.transform!.toMatrix4().storage[0], 1.5);
        expect(box.transform!.toMatrix4().storage[5], 1.5);
      });

      test('transform scale 构造支持单轴、双轴和三轴缩放', () {
        final uniform = const Transform.scale(1.5).toMatrix4();
        expect(uniform.storage[0], 1.5);
        expect(uniform.storage[5], 1.5);
        expect(uniform.storage[10], 1.0);

        final xy = const Transform.scale(1.5, 0.8).toMatrix4();
        expect(xy.storage[0], 1.5);
        expect(xy.storage[5], 0.8);
        expect(xy.storage[10], 1.0);

        final xyz = const Transform.scale(1.5, 0.8, 2.0).toMatrix4();
        expect(xyz.storage[0], 1.5);
        expect(xyz.storage[5], 0.8);
        expect(xyz.storage[10], 2.0);
      });

      test('transform scaleX / scaleY / scaleZ / scale3d 构造写入对应轴', () {
        final x = const Transform.scaleX(2).toMatrix4();
        expect(x.storage[0], 2);
        expect(x.storage[5], 1);
        expect(x.storage[10], 1);

        final y = const Transform.scaleY(3).toMatrix4();
        expect(y.storage[0], 1);
        expect(y.storage[5], 3);
        expect(y.storage[10], 1);

        final z = const Transform.scaleZ(4).toMatrix4();
        expect(z.storage[0], 1);
        expect(z.storage[5], 1);
        expect(z.storage[10], 4);

        final xyz = const Transform.scale3d(2, 3, 4).toMatrix4();
        expect(xyz.storage[0], 2);
        expect(xyz.storage[5], 3);
        expect(xyz.storage[10], 4);
      });

      test('transform translate 便捷构造写入对应轴', () {
        final xy = const Transform.translate(12, 8).toMatrix4();
        expect(xy.storage[12], 12);
        expect(xy.storage[13], 8);
        expect(xy.storage[14], 0);

        final xyz = const Transform.translate(12, 8, 4).toMatrix4();
        expect(xyz.storage[12], 12);
        expect(xyz.storage[13], 8);
        expect(xyz.storage[14], 4);

        expect(const Transform.translateX(3).toMatrix4().storage[12], 3);
        expect(const Transform.translateY(5).toMatrix4().storage[13], 5);
        expect(const Transform.translateZ(7).toMatrix4().storage[14], 7);
      });

      test('transform rotate / skew / perspective 便捷构造写入矩阵', () {
        final rz = Transform.rotate(math.pi / 2).toMatrix4();
        expect(rz.storage[0], closeTo(0, 0.0001));
        expect(rz.storage[1], closeTo(1, 0.0001));
        expect(rz.storage[4], closeTo(-1, 0.0001));
        expect(rz.storage[5], closeTo(0, 0.0001));

        final rx = Transform.rotateX(math.pi / 2).toMatrix4();
        expect(rx.storage[5], closeTo(0, 0.0001));
        expect(rx.storage[6], closeTo(1, 0.0001));
        expect(rx.storage[9], closeTo(-1, 0.0001));

        final ry = Transform.rotateY(math.pi / 2).toMatrix4();
        expect(ry.storage[0], closeTo(0, 0.0001));
        expect(ry.storage[2], closeTo(-1, 0.0001));
        expect(ry.storage[8], closeTo(1, 0.0001));

        final skewed = Transform.skewX(math.pi / 4).toMatrix4();
        expect(skewed.storage[4], closeTo(1, 0.0001));

        final projected = const Transform.perspective(500).toMatrix4();
        expect(projected.storage[11], closeTo(-0.002, 0.000001));
      });

      testWidgets('transform matrix4 入口保留完整矩阵分量', (tester) async {
        final m = Matrix4.identity()
          ..translateByDouble(12, 8, 0, 1)
          ..scaleByDouble(1, 1, 2, 1);
        await tester.pumpWidget(
          _semanticsFreeApp(
            Div(
              style: Style(transform: Transform.matrix4(m)),
              child: const Text('x'),
            ),
          ),
        );
        final matrix = findRender(tester).committedResolvedStyle.box.transform!.toMatrix4();
        expect(matrix.storage[12], 12);
        expect(matrix.storage[13], 8);
        expect(matrix.storage[10], 2);
      });

      test('Transform.alignment() 链式产出带 origin 的副本', () {
        const base = Transform.scale(2);
        expect(base.origin, isNull, reason: '原始 .scale 无 origin');
        final tl = base.alignment(Alignment.topLeft);
        final br = base.alignment(Alignment.bottomRight);
        expect(tl.origin, Alignment.topLeft);
        expect(br.origin, Alignment.bottomRight);
        // 矩阵分量不变（仅换 origin 字段）
        expect(tl.toMatrix4().storage[0], 2);
        expect(tl.toMatrix4().storage[5], 2);
        // 不同 origin 的 Transform 不相等
        expect(tl == br, isFalse);
        // 相同 origin 相等（同时 == 依赖 16 分量 + origin 均相等）
        expect(tl, base.alignment(Alignment.topLeft));
      });

      testWidgets('.alignment(topLeft) 链式 origin：未设 transformOrigin 时绕 topLeft', (tester) async {
        // 验回退顺序 transformOrigin ?? transform.origin ?? center 真的尊重 transform.origin。
        // 100×100 box，scale(2)。没有 transformOrigin：
        //   - origin = transform.origin = topLeft → effective: T(0,0)·S(2)·T(0,0) = S(2)
        //   - paint 时画到 (0, 0, 200, 200)
        // 如果 origin 错误退回 center：S 围绕 (50,50) → 画到 (-50, -50, 150, 150)
        final t = const Transform.scale(2).alignment(Alignment.topLeft);
        await tester.pumpWidget(
          _semanticsFreeApp(
            Div(
              style: Style(width: 100, height: 100, transform: t),
              child: const Text('x'),
            ),
          ),
        );
        final box = findRender(tester).committedResolvedStyle.box;
        expect(box.transform!.origin, Alignment.topLeft);
        expect(box.transformOrigin, isNull, reason: 'field 未设，回退到 transform.origin');
      });

      testWidgets('Box.transformOrigin 覆盖 transform.origin', (tester) async {
        final t = const Transform.scale(2).alignment(Alignment.topLeft);
        await tester.pumpWidget(
          _semanticsFreeApp(
            Div(
              style: Style(transform: t, transformOrigin: Alignment.bottomRight),
              child: const Text('x'),
            ),
          ),
        );
        final box = findRender(tester).committedResolvedStyle.box;
        // 两源同时存在时，field 优先（document spec）
        expect(box.transformOrigin, Alignment.bottomRight);
        // transform 的 origin 字段保留不变（仅 paint / hit-test 选 field）
        expect(box.transform!.origin, Alignment.topLeft);
      });

      test('Transform.rotate3d 极小 axis 退化到 identity（避免 NaN 污染）', () {
        // 沿 axis (1e-200, 0, 0) 旋转 π —— length=1e-200，归一化会产 ±Inf/NaN。
        // B2 修复：length < 1e-12 直接返回 identity。
        final m = Transform.rotate3d(1e-200, 0, 0, math.pi).toMatrix4();
        // identity 矩阵分量
        expect(m.storage[0], 1.0);
        expect(m.storage[5], 1.0);
        expect(m.storage[10], 1.0);
        // 无 NaN
        for (var i = 0; i < 16; i++) {
          expect(m.storage[i].isFinite, isTrue, reason: 'storage[$i] 不能是 NaN/Inf');
        }
      });
    });

    group('非继承约束（CSS 盒模型字段子不继承）', () {
      testWidgets('父 padding 不传到子', (tester) async {
        const parentKey = ValueKey('padding-parent');
        const childKey = ValueKey('padding-child');

        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              key: parentKey,
              style: Style(padding: .all(16)),
              child: Div(key: childKey, child: 'child'),
            ),
          ),
        );
        final parent = tester.renderObject<RenderDiv>(find.byKey(parentKey));
        final child = tester.renderObject<RenderDiv>(find.byKey(childKey));
        expect(parent.committedResolvedStyle.box.padding, const EdgeInsets.all(16));
        expect(child.committedResolvedStyle.box.padding, isNull, reason: '子节点 padding 必须为 null（CSS 不继承）');
      });

      testWidgets('父 boxShadow / opacity 不传到子', (tester) async {
        const childKey = ValueKey('shadow-opacity-child');

        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(opacity: 0.5, boxShadow: [flutter.BoxShadow(blurRadius: 4)]),
              child: Div(key: childKey, child: 'c'),
            ),
          ),
        );
        final child = tester.renderObject<RenderDiv>(find.byKey(childKey));
        expect(child.committedResolvedStyle.box.opacity, isNull);
        expect(child.committedResolvedStyle.box.boxShadow, isNull);
      });
    });

    group('状态变体 + paint-only damage 不变量', () {
      testWidgets('onHover 切 opacity：不触发父 markNeedsLayout', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const TestBox(
              width: 200,
              height: 40,
              child: Div(style: Style(opacity: 1.0, onHover: Style(opacity: 0.5))),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final r = findRender(tester);
        final layoutsBefore = r.debugLayoutCount;

        DivElement.from(r)!.setHover(true);
        await tester.pump();

        // cascade 后 opacity 切到 0.5
        expect(r.committedResolvedStyle.box.opacity, 0.5);
        // opacity 是 paint-only → 不应 relayout
        expect(r.debugLayoutCount, layoutsBefore, reason: 'opacity paint-only damage：hover 切换不应 markNeedsLayout');
      });

      testWidgets('onHover 切 boxShadow / borderRadius：仅 paint', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const TestBox(
              width: 200,
              height: 40,
              child: Div(
                style: Style(
                  borderRadius: BorderRadius.all(Radius.elliptical(4, 4)),
                  boxShadow: [flutter.BoxShadow(blurRadius: 2)],
                  onHover: Style(
                    borderRadius: BorderRadius.all(Radius.elliptical(16, 16)),
                    boxShadow: [flutter.BoxShadow(blurRadius: 12)],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final r = findRender(tester);
        final layoutsBefore = r.debugLayoutCount;

        DivElement.from(r)!.setHover(true);
        await tester.pump();

        final box = r.committedResolvedStyle.box;
        expect(box.borderRadius?.resolve(TextDirection.ltr).topLeft.x, 16);
        expect((box.boxShadow as List<flutter.BoxShadow>)[0].blurRadius, 12);
        expect(r.debugLayoutCount, layoutsBefore);
      });
    });
  });

  group('附加视觉字段', () {
    Widget shell(Widget child) => ElTestApp(
      home: ElTestScaffold(
        body: TestFrame(alignment: Alignment.topLeft, child: child),
      ),
    );

    RenderDiv render(WidgetTester tester) => tester.renderObjectList<RenderDiv>(find.byType(Div)).first;

    group('cascade 端到端写入', () {
      testWidgets('gradient 写入 box', (tester) async {
        await tester.pumpWidget(
          shell(
            const Div(
              style: Style(gradient: flutter.LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF0000FF)])),
            ),
          ),
        );
        final box = render(tester).committedResolvedStyle.box;
        expect(box.gradient, isA<flutter.LinearGradient>());
        expect((box.gradient! as flutter.LinearGradient).colors, [const Color(0xFFFF0000), const Color(0xFF0000FF)]);
      });

      testWidgets('backgroundImage（DecorationImage 单字段）写入 box', (tester) async {
        // 用 fake provider（永远 pending） —— 让 paint 时 image 还没 resolve，
        // DecorationImagePainter 早退，不抛错。
        const image = DecorationImage(
          image: _FakeImageProvider(),
          fit: BoxFit.cover,
          alignment: Alignment.center,
          repeat: ImageRepeat.noRepeat,
        );
        await tester.pumpWidget(shell(const Div(style: Style(backgroundImage: image))));
        final box = render(tester).committedResolvedStyle.box;
        expect(box.backgroundImage, isNotNull);
        expect(box.backgroundImage!.fit, BoxFit.cover);
        expect(box.backgroundImage!.repeat, ImageRepeat.noRepeat);
      });

      testWidgets('aspectRatio 写入 box', (tester) async {
        await tester.pumpWidget(shell(const Div(style: Style(aspectRatio: 16 / 9))));
        expect(render(tester).committedResolvedStyle.box.aspectRatio, 16 / 9);
      });

      testWidgets('backdropFilter 写入 box', (tester) async {
        const filter = Filter(blur: 8);
        await tester.pumpWidget(shell(Div(style: Style(backdropFilter: filter))));
        expect(render(tester).committedResolvedStyle.box.backdropFilter, same(filter));
      });
    });

    group('按字段路由 damage', () {
      test('paint-only：gradient / backgroundImage / outline / filter / backdropFilter', () {
        const paintOnly = <TransitionField>[
          TransitionField.gradient,
          TransitionField.backgroundImage,
          TransitionField.outline,
          TransitionField.filter,
          TransitionField.backdropFilter,
        ];
        for (final f in paintOnly) {
          expect(f.affectsPaint, isTrue, reason: '${f.name} 应 paint');
          expect(f.affectsLayout, isFalse, reason: '${f.name} 不应 layout');
          expect(f.isInherited, isFalse, reason: '${f.name} 不应 inherit');
        }
      });

      test('aspectRatio：layout-only', () {
        const s = TransitionField.aspectRatio;
        expect(s.affectsLayout, isTrue);
        expect(s.affectsPaint, isFalse);
        expect(s.isInherited, isFalse);
      });

      test('aspectRatio 可 lerp（数值）', () {
        expect(TransitionField.aspectRatio.isDiscrete, isFalse);
      });

      test('可插值视觉字段：gradient / outline / aspectRatio', () {
        expect(TransitionField.gradient.isDiscrete, isFalse);
        expect(TransitionField.gradient.lerp, same(FieldLerp.gradient));
        expect(TransitionField.outline.isDiscrete, isFalse);
        expect(TransitionField.outline.lerp, same(FieldLerp.outline));
        expect(TransitionField.aspectRatio.isDiscrete, isFalse);
      });

      test('无法平滑插值的引用字段 step 切换：backgroundImage', () {
        expect(TransitionField.backgroundImage.isDiscrete, isTrue);
      });

      test('filter / backdropFilter 可平滑插值（Filter 聚合 lerp）', () {
        for (final f in <TransitionField>[TransitionField.filter, TransitionField.backdropFilter]) {
          expect(f.isDiscrete, isFalse, reason: f.name);
          expect(f.lerp, same(FieldLerp.filter), reason: f.name);
        }
      });
    });

    group('非继承约束', () {
      testWidgets('父 gradient / outline / aspectRatio 不传给子（无 backgroundImage 避免资源加载）', (tester) async {
        const parentKey = ValueKey('visual-parent');
        const childKey = ValueKey('visual-child');

        await tester.pumpWidget(
          shell(
            const Div(
              key: parentKey,
              style: Style(
                gradient: flutter.LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF0000FF)]),
                outline: Outline(outlineColor: Color(0xFF000000), outlineWidth: 1),
                aspectRatio: 2,
              ),
              child: Div(key: childKey, child: 'inner'),
            ),
          ),
        );
        final parent = tester.renderObject<RenderDiv>(find.byKey(parentKey));
        final child = tester.renderObject<RenderDiv>(find.byKey(childKey));
        expect(parent.committedResolvedStyle.box.gradient, isNotNull);
        expect(child.committedResolvedStyle.box.gradient, isNull, reason: 'gradient 非继承');
        expect(child.committedResolvedStyle.box.outline, isNull, reason: 'outline 非继承');
        expect(child.committedResolvedStyle.box.aspectRatio, isNull, reason: 'aspectRatio 非继承');
      });
    });

    group('状态变体切换', () {
      testWidgets('onHover 切 gradient：cascade 后值变化', (tester) async {
        await tester.pumpWidget(
          shell(
            const TestBox(
              width: 200,
              height: 40,
              child: Div(
                style: Style(
                  gradient: flutter.LinearGradient(colors: [Color(0xFFFF0000), Color(0xFFFF8800)]),
                  onHover: Style(gradient: flutter.LinearGradient(colors: [Color(0xFF00FF00), Color(0xFF008800)])),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final r = render(tester);
        // 初始：红
        final init = r.committedResolvedStyle.box.gradient! as flutter.LinearGradient;
        expect(init.colors.first, const Color(0xFFFF0000));

        DivElement.from(r)!.setHover(true);
        await tester.pump();

        // hover 后：绿
        final hover = r.committedResolvedStyle.box.gradient! as flutter.LinearGradient;
        expect(hover.colors.first, const Color(0xFF00FF00));
      });
    });
  });

  group('裁剪路径', () {
    test('方向预设在非正方形盒中保留箭头与杆部比例', () {
      final probes = <AxisDirection, (Offset, Offset, Offset)>{
        .right: (Offset(98, 20), Offset(5, 20), Offset(5, 2)),
        .left: (Offset(2, 20), Offset(95, 20), Offset(95, 2)),
        .down: (Offset(50, 39), Offset(50, 2), Offset(2, 2)),
        .up: (Offset(50, 1), Offset(50, 38), Offset(2, 38)),
      };
      for (final entry in probes.entries) {
        final path = Clipper.arrow(pointTo: entry.key).getClip(Size(100, 40));
        expect(path.getBounds(), Rect.fromLTWH(0, 0, 100, 40));
        expect(path.contains(entry.value.$1), isTrue);
        expect(path.contains(entry.value.$2), isTrue);
        expect(path.contains(entry.value.$3), isFalse);
      }
    });

    test('圆内接预设在非正方形盒中保持等比，返回路径可独立修改', () {
      for (final clipper in [Clipper.star(), Clipper.polygon(sides: 4)]) {
        final wide = clipper.getClip(Size(100, 40));
        expect(wide.getBounds().left, greaterThanOrEqualTo(30));
        expect(wide.getBounds().right, lessThanOrEqualTo(70));
        expect(wide.contains(Offset(50, 20)), isTrue);
        wide.reset();
        final tall = clipper.getClip(Size(40, 100));
        expect(tall.getBounds().top, greaterThanOrEqualTo(30));
        expect(tall.getBounds().bottom, lessThanOrEqualTo(70));
        expect(tall.contains(Offset(20, 50)), isTrue);
        expect(clipper.getClip(Size(100, 40)).contains(Offset(50, 20)), isTrue);
      }
    });

    group('Clipper 预设 == / hashCode', () {
      test('triangle 相同参数 == true', () {
        const a = Clipper.triangle();
        const b = Clipper.triangle();
        const c = Clipper.triangle(pointTo: AxisDirection.down);
        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a == c, isFalse);
      });

      test('star 相同参数 == true', () {
        const a = Clipper.star();
        const b = Clipper.star();
        const c = Clipper.star(points: 6);
        expect(a, equals(b));
        expect(a == c, isFalse);
      });

      test('diamond 无参 所有实例相等', () {
        expect(const Clipper.diamond() == const Clipper.diamond(), isTrue);
      });

      test('parallelogram skew 不同 != ', () {
        expect(const Clipper.parallelogram(skew: 0.2) == const Clipper.parallelogram(skew: 0.3), isFalse);
      });

      test('跨 variant != ', () {
        expect(const Clipper.triangle() == const Clipper.diamond(), isFalse);
      });
    });

    group('Clipper.triangle 几何', () {
      test('pointTo: up → 顶点 (w/2, 0)，底边 (0,h) (w,h)', () {
        const c = Clipper.triangle();
        final path = c.getClip(const Size(100, 80));
        // 中线靠底 → 三角内部
        expect(path.contains(const Offset(50, 60)), isTrue);
        // 顶点稍下方 → 三角内部
        expect(path.contains(const Offset(50, 10)), isTrue);
        // 上方角落不在三角内
        expect(path.contains(const Offset(2, 2)), isFalse);
        expect(path.contains(const Offset(98, 2)), isFalse);
      });

      test('pointTo: down → 顶点 (w/2, h)', () {
        const c = Clipper.triangle(pointTo: AxisDirection.down);
        final path = c.getClip(const Size(100, 80));
        // 顶部中线（朝下三角的"底边"）
        expect(path.contains(const Offset(50, 10)), isTrue);
        // 顶部左侧（仍在底边内）
        expect(path.contains(const Offset(10, 5)), isTrue);
        // 底部两角不在
        expect(path.contains(const Offset(2, 75)), isFalse);
        expect(path.contains(const Offset(98, 75)), isFalse);
      });
    });

    group('Clipper.diamond 几何', () {
      test('4 边中点连线', () {
        const c = Clipper.diamond();
        final path = c.getClip(const Size(100, 80));
        // 中心命中
        expect(path.contains(const Offset(50, 40)), isTrue);
        // 4 角不命中
        expect(path.contains(const Offset(0, 0)), isFalse);
        expect(path.contains(const Offset(100, 0)), isFalse);
        expect(path.contains(const Offset(0, 80)), isFalse);
        expect(path.contains(const Offset(100, 80)), isFalse);
      });
    });

    group('Clipper.star 几何', () {
      test('5 角星 默认参数 中心命中、角外区不命中', () {
        const c = Clipper.star();
        final path = c.getClip(const Size(100, 100));
        // 中心
        expect(path.contains(const Offset(50, 50)), isTrue);
        // 顶部尖角附近（外半径 = 50，朝上 → (50, 0) 附近）
        expect(path.contains(const Offset(50, 2)), isTrue);
        // 四角空白
        expect(path.contains(const Offset(2, 2)), isFalse);
        expect(path.contains(const Offset(98, 98)), isFalse);
      });
    });

    group('Clipper.polygon 几何', () {
      test('六边形 默认 rotation=0 第一个顶点在右', () {
        const c = Clipper.polygon();
        final path = c.getClip(const Size(100, 100));
        // 中心
        expect(path.contains(const Offset(50, 50)), isTrue);
        // 右侧顶点 (100, 50) 附近
        expect(path.contains(const Offset(98, 50)), isTrue);
        // 四角不在
        expect(path.contains(const Offset(2, 2)), isFalse);
      });
    });

    group('Clipper.trapezoid 几何', () {
      test('topRatio: 0.6 等腰梯形，顶边内缩', () {
        const c = Clipper.trapezoid();
        final path = c.getClip(const Size(100, 80));
        // 底边居中命中
        expect(path.contains(const Offset(50, 78)), isTrue);
        // 顶边窄了：(20, 0) ~ (80, 0) 范围内命中
        expect(path.contains(const Offset(50, 2)), isTrue);
        // 顶边外的角落不命中
        expect(path.contains(const Offset(2, 2)), isFalse);
        expect(path.contains(const Offset(98, 2)), isFalse);
      });
    });

    group('Box.clipper 字段管线', () {
      test('Box.initial.clipper 是 null', () {
        expect(ResolvedBox.initial.clipPath, isNull);
      });

      test('缓冲提交 写 clipper 返回新对象，Box.initial 不变', () {
        const clipper = Clipper.triangle();
        final updated = (BoxStyleBuffer()..clipPath = clipper).build();
        expect(updated.clipPath, same(clipper));
        expect(ResolvedBox.initial.clipPath, isNull);
      });

      test('clipper 字段元数据：paint damage, discrete, !inherited, lerp = step', () {
        const spec = TransitionField.clipPath;
        expect(FieldMask.has(boxGroupMask, TransitionField.clipPath.index), isTrue);
        expect(spec.isInherited, isFalse);
        expect(spec.isDiscrete, isTrue);
        expect(spec.lerp, same(FieldLerp.step));
        expect(spec.affectsPaint, isTrue);
        expect(spec.affectsLayout, isFalse);
      });
    });

    group('cascade 端到端', () {
      testWidgets('Style.clipper 写到 committed box.clipper', (tester) async {
        const clipper = Clipper.triangle();
        await tester.pumpWidget(
          const ElTestApp(
            home: ElTestScaffold(
              body: Div(
                style: Style(width: 100, height: 80, bgColor: Color(0xFFFF0000), clipPath: clipper),
              ),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        expect(render.committedResolvedStyle.box.clipPath, same(clipper));
      });
    });

    group('hitTest：clip path 外不命中', () {
      Widget shell(Widget child) => ElTestApp(
        home: TestFrame(alignment: Alignment.topLeft, child: child),
      );

      bool hitRender(RenderDiv render, Offset localPosition) {
        final result = BoxHitTestResult();
        render.hitTest(result, position: localPosition);
        return result.path.any((entry) => identical(entry.target, render));
      }

      testWidgets('triangle 朝上：底边中线命中，左上角不命中', (tester) async {
        var tapped = 0;
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) => tapped++),
              style: const Style(width: 100, height: 80, bgColor: Color(0xFFFF0000), clipPath: Clipper.triangle()),
            ),
          ),
        );

        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        // 顶点附近（接近 50, 0）命中
        expect(hitRender(render, const Offset(50, 4)), isTrue);
        // 底边中部命中
        expect(hitRender(render, const Offset(50, 78)), isTrue);
        // 左上角（base 内 path 外）不命中
        expect(hitRender(render, const Offset(2, 2)), isFalse);
        // 右上角不命中
        expect(hitRender(render, const Offset(98, 2)), isFalse);
        // base 外肯定不命中
        expect(hitRender(render, const Offset(150, 50)), isFalse);

        // 事件路径也对：顶点 tap 触发
        await tester.tapAt(const Offset(50, 78));
        expect(tapped, 1);
      });

      testWidgets('diamond：中心命中、4 角不命中', (tester) async {
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) {}),
              style: const Style(width: 100, height: 80, bgColor: Color(0xFFFF0000), clipPath: Clipper.diamond()),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        expect(hitRender(render, const Offset(50, 40)), isTrue);
        expect(hitRender(render, const Offset(2, 2)), isFalse);
        expect(hitRender(render, const Offset(98, 78)), isFalse);
      });

      testWidgets('自定义 CustomClipper<Path>：圆形裁剪', (tester) async {
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) {}),
              style: const Style(width: 100, height: 100, bgColor: Color(0xFFFF0000), clipPath: _OvalClipper()),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        // 中心命中
        expect(hitRender(render, const Offset(50, 50)), isTrue);
        // 4 角不命中（圆外）
        expect(hitRender(render, const Offset(2, 2)), isFalse);
        expect(hitRender(render, const Offset(98, 98)), isFalse);
      });

      testWidgets('borderRadius + clipBehavior：圆角外不命中', (tester) async {
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) {}),
              style: const Style(
                width: 100,
                height: 100,
                bgColor: Color(0xFFFF0000),
                borderRadius: BorderRadius.all(Radius.elliptical(50, 50)),
                clipBehavior: Clip.antiAlias,
              ),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        expect(hitRender(render, const Offset(50, 50)), isTrue);
        expect(hitRender(render, const Offset(2, 2)), isFalse);
        expect(hitRender(render, const Offset(98, 98)), isFalse);
      });

      testWidgets('circle + clipBehavior：圆形外不命中', (tester) async {
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) {}),
              style: const Style(
                width: 100,
                height: 100,
                bgColor: Color(0xFFFF0000),
                borderRadius: BorderRadius.all(Radius.circular(9999)),
                clipBehavior: Clip.antiAlias,
              ),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        expect(hitRender(render, const Offset(50, 50)), isTrue);
        expect(hitRender(render, const Offset(2, 2)), isFalse);
        expect(hitRender(render, const Offset(98, 98)), isFalse);
      });

      testWidgets('clipper 优先级高于 hover 合成出的 borderRadius hit-test', (tester) async {
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) {}),
              style: const Style(
                width: 100,
                height: 100,
                bgColor: Color(0xFFFF0000),
                clipPath: _RectClipper(),
                clipBehavior: Clip.antiAlias,
                onHover: Style(borderRadius: BorderRadius.all(Radius.elliptical(50, 50))),
              ),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        DivElement.from(render)!.setHover(true);
        await tester.pump();

        expect(render.committedResolvedStyle.box.clipPath, isNotNull);
        expect(hitRender(render, const Offset(2, 2)), isTrue, reason: 'custom clipper 命中后不应再叠加圆角裁剪');
      });

      testWidgets('CustomClipper reclip notifier 触发同实例重新裁剪', (tester) async {
        final clipper = _TogglingClipper();
        await tester.pumpWidget(
          shell(
            Div(
              event: Event(onTap: (_) {}),
              style: Style(width: 100, height: 100, bgColor: const Color(0xFFFF0000), clipPath: clipper),
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));

        expect(hitRender(render, const Offset(75, 50)), isFalse, reason: '初始裁剪只保留左半边');

        clipper.showFull = true;
        await tester.pump();

        expect(hitRender(render, const Offset(75, 50)), isTrue, reason: 'reclip 后同一个 clipper 实例应重新使用新 path');
        expect(clipper.clipCount, greaterThanOrEqualTo(2));
      });
    });
  });

  group('原生圆角字段', () {
    test('逻辑圆角在字段读写后仍按方向解析', () {
      final radius = BorderRadiusDirectional.only(topStart: Radius.circular(4), bottomEnd: Radius.circular(12));
      final builder = ResolvedStyleBuilder.empty();
      TransitionField.borderRadius.write(builder, radius);
      final box = builder.build().box;
      expect(identical(box.borderRadius, radius), isTrue);
      final rtl = DivBoxPainter.effectiveBorderRadius(box, textDirection: TextDirection.rtl)!;
      expect(rtl.topRight, Radius.circular(4));
      expect(rtl.bottomLeft, Radius.circular(12));
      expect(rtl.topLeft, Radius.zero);
    });

    test('物理与逻辑圆角连续插值，null 端从零圆角进入', () {
      final mid = FieldLerp.borderRadius(
        BorderRadius.all(Radius.circular(4)),
        BorderRadiusDirectional.only(topStart: Radius.circular(20)),
        0.5,
      ) as BorderRadiusGeometry;
      expect(mid.resolve(TextDirection.rtl).topRight.x, 12);
      expect(mid.resolve(TextDirection.rtl).topLeft.x, 2);
      final fromNull = FieldLerp.borderRadius(null, BorderRadius.all(Radius.circular(20)), 0.5) as BorderRadiusGeometry;
      expect(fromNull.resolve(TextDirection.ltr).topLeft.x, 10);
    });

    testWidgets('原生 CircleBorder 在长方形视图中保留内接圆的绘制与命中', (tester) async {
      final boundaryKey = GlobalKey();
      final clipper = ShapeBorderClipper(shape: CircleBorder());
      await tester.pumpWidget(
        _semanticsFreeApp(
          RepaintBoundary(
            key: boundaryKey,
            child: Div(
              style: Style(width: 80, height: 40, bgColor: Color(0xFFFF0000), clipPath: clipper),
            ),
          ),
        ),
      );
      final render = tester.renderObject<RenderDiv>(find.byType(Div));
      expect(clipper.getClip(Size(80, 40)).getBounds(), Rect.fromLTWH(20, 0, 40, 40));
      expect(render.hitTest(BoxHitTestResult(), position: Offset(5, 20)), isFalse);
      expect(render.hitTest(BoxHitTestResult(), position: Offset(40, 20)), isTrue);
      final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        try {
          final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          expect(pixels.getUint8((20 * image.width + 5) * 4 + 3), 0);
          expect(pixels.getUint8((20 * image.width + 40) * 4), 255);
          expect(pixels.getUint8((20 * image.width + 40) * 4 + 3), 255);
        } finally {
          image.dispose();
        }
      });
    });
  });

  group('边框值', () {
    group('值语义', () {
      test('.all 四边统一', () {
        final b = Border.all(borderWidth: 2, borderColor: const Color(0xFF112233));
        expect(b.isUniform, isTrue);
        expect(b.borderTop.borderWidth, 2);
        expect(b.borderTop.borderColor, const Color(0xFF112233));
        expect(b.borderTop, b.borderLeft);
      });

      test('.all const 可用（uniform 双存储形态）', () {
        const b = Border.all(borderWidth: 2, borderColor: Color(0xFF112233), borderStyle: BorderStyle.dashed);
        expect(b.isUniform, isTrue);
        expect(
          b.borderTop,
          const BorderSide(borderWidth: 2, borderColor: Color(0xFF112233), borderStyle: BorderStyle.dashed),
        );
        // const 规范化：同参数 const 实例 identical
        expect(
          identical(
            b,
            const Border.all(borderWidth: 2, borderColor: Color(0xFF112233), borderStyle: BorderStyle.dashed),
          ),
          isTrue,
        );
        // 默认值与旧 factory 口径一致
        const d = Border.all();
        expect(d.borderTop, const BorderSide());
      });

      test('uniform / sides 双形态跨形态等值', () {
        const side = BorderSide(borderWidth: 2, borderColor: Color(0xFF112233));
        const all = Border.all(borderWidth: 2, borderColor: Color(0xFF112233));
        const fromSide = Border.fromSide(side);
        const only = Border.only(borderTop: side, borderRight: side, borderBottom: side, borderLeft: side);
        expect(all, fromSide);
        expect(all, only);
        expect(all.hashCode, fromSide.hashCode);
        expect(all.hashCode, only.hashCode);
        // copyWith 从 uniform 形态出发仍正确
        expect(all.copyWith(borderTop: BorderSide.none).borderTop, BorderSide.none);
        expect(all.copyWith(borderTop: BorderSide.none).borderBottom, side);
      });

      test('.only 单边，未声明边为 none', () {
        const b = Border.only(borderBottom: BorderSide(borderWidth: 1));
        expect(b.borderBottom.borderWidth, 1);
        expect(b.borderTop, BorderSide.none);
        expect(b.isUniform, isFalse);
      });

      test('.symmetric', () {
        const b = Border.symmetric(horizontal: BorderSide(borderWidth: 3));
        expect(b.borderTop.borderWidth, 3);
        expect(b.borderBottom.borderWidth, 3);
        expect(b.borderLeft, BorderSide.none);
      });

      test('.fromSide const 可用', () {
        const b = Border.fromSide(BorderSide(borderWidth: 2, borderColor: Color(0xFF000000)));
        expect(b.isUniform, isTrue);
      });

      test('等值 / 哈希', () {
        expect(Border.all(borderWidth: 2), Border.all(borderWidth: 2));
        expect(Border.all(borderWidth: 2).hashCode, Border.all(borderWidth: 2).hashCode);
        expect(Border.all(borderWidth: 2) == Border.all(borderWidth: 3), isFalse);
      });
    });

    group('值级 lerp', () {
      test('width 数值级插值 + color lerp', () {
        final mid = Border.lerp(Border.all(borderWidth: 0), Border.all(borderWidth: 10), 0.5)!;
        expect(mid.borderTop.borderWidth, 5.0);
      });

      test('单侧 null step（多 side 无通用零值替换）', () {
        final to = Border.all(borderWidth: 2);
        expect(Border.lerp(null, to, 0.4), isNull);
        expect(identical(Border.lerp(null, to, 0.6), to), isTrue);
      });

      Border perSideLerp(Border a, Border b, double t) => Border.only(
        borderTop: BorderSide.lerp(a.borderTop, b.borderTop, t),
        borderRight: BorderSide.lerp(a.borderRight, b.borderRight, t),
        borderBottom: BorderSide.lerp(a.borderBottom, b.borderBottom, t),
        borderLeft: BorderSide.lerp(a.borderLeft, b.borderLeft, t),
        align: t < 0.5 ? a.align : b.align,
      );

      test('两端统一时单边插值四边共享，结果与逐边插值等值（含超调、摆位、空值与线型）', () {
        BorderSide fresh() => BorderSide(borderWidth: 1.5, borderColor: const Color(0xFF6366F1));
        const sides = [
          BorderSide(borderWidth: 1, borderColor: Color(0xFF3B82F6)),
          BorderSide(borderWidth: 3, borderColor: Color(0x80EF4444), borderStyle: BorderStyle.dashed),
          BorderSide(borderWidth: 2, borderColor: Color(0x00000000), borderStyle: BorderStyle.dotted),
          BorderSide(borderWidth: null, borderColor: null),
          BorderSide.none,
        ];
        final borders = <Border>[
          for (final align in BorderAlign.values) ...[
            for (final side in sides) Border.fromSide(side, align: align),
            Border.all(
              borderWidth: 4,
              borderColor: const Color(0xFF10B981),
              borderStyle: BorderStyle.dashed,
              align: align,
            ),
            // 四边等值但不同实例，同样属于统一边框。
            Border.only(
              borderTop: fresh(),
              borderRight: fresh(),
              borderBottom: fresh(),
              borderLeft: fresh(),
              align: align,
            ),
          ],
        ];
        const ts = [-0.25, 0.0, 0.25, 0.5, 0.75, 1.0, 1.25];
        for (final a in borders) {
          expect(a.isUniform, isTrue, reason: '$a');
          for (final b in borders) {
            if (identical(a, b)) continue;
            for (final t in ts) {
              final actual = Border.lerp(a, b, t)!;
              final expected = perSideLerp(a, b, t);
              expect(actual, expected, reason: '$a → $b @ $t');
              expect(actual.hashCode, expected.hashCode, reason: '$a → $b @ $t');
              expect(actual.align, expected.align);
              expect(actual.isUniform, isTrue);
              expect(identical(actual.borderTop, actual.borderRight), isTrue, reason: '四边共享同一插值结果');
              expect(identical(actual.borderTop, actual.borderBottom), isTrue);
              expect(identical(actual.borderTop, actual.borderLeft), isTrue);
            }
          }
        }
      });

      test('非统一与统一边框互相插值仍逐边计算', () {
        const uniform = Border.all(borderWidth: 2, borderColor: Color(0xFF3B82F6), align: BorderAlign.center);
        const bottomOnly = Border.only(
          borderBottom: BorderSide(borderWidth: 4, borderColor: Color(0xFFEF4444), borderStyle: BorderStyle.dashed),
        );
        for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
          final forward = Border.lerp(bottomOnly, uniform, t)!;
          expect(forward, perSideLerp(bottomOnly, uniform, t));
          expect(forward.align, t < 0.5 ? BorderAlign.inside : BorderAlign.center);
          final backward = Border.lerp(uniform, bottomOnly, t)!;
          expect(backward, perSideLerp(uniform, bottomOnly, t));
          expect(backward.borderTop, BorderSide.lerp(uniform.borderTop, BorderSide.none, t));
        }
      });
    });
  });

  group('原生边距字段', () {
    test('逻辑边距不做数值包装，读写与等值构建保留原引用', () {
      final padding = EdgeInsetsDirectional.only(start: 12, top: 4, end: 8);
      final builder = ResolvedStyleBuilder.empty();
      TransitionField.padding.write(builder, padding);
      final first = builder.build();
      expect(identical(first.box.padding, padding), isTrue);
      expect(first.box.padding!.resolve(TextDirection.rtl), EdgeInsets.fromLTRB(8, 4, 12, 0));
      final unchanged = ResolvedStyleBuilder.fromExisting(first)..box.padding = padding;
      expect(identical(unchanged.build().box, first.box), isTrue);
    });

    test('物理与逻辑边距平滑插值，两种方向都正确', () {
      final mid = FieldLerp.edgeInsets(
        EdgeInsets.only(left: 8),
        EdgeInsetsDirectional.only(start: 12),
        0.5,
      ) as EdgeInsetsGeometry;
      expect(mid.resolve(TextDirection.ltr), EdgeInsets.only(left: 10));
      expect(mid.resolve(TextDirection.rtl), EdgeInsets.only(left: 4, right: 6));
      final fromNull = FieldLerp.edgeInsets(null, EdgeInsets.all(10), 0.5) as EdgeInsetsGeometry;
      expect(fromNull.resolve(TextDirection.ltr), EdgeInsets.all(5));
    });
  });

  group('滤镜值', () {
    group('Filter 值语义', () {
      test('结构等值 ==', () {
        expect(const Filter(blur: 8, saturate: 1.4), const Filter(blur: 8, saturate: 1.4));
        expect(const Filter(blur: 8), isNot(const Filter(blur: 9)));
        expect(const Filter(blur: 8).hashCode, const Filter(blur: 8).hashCode);
      });

      test('isIdentity：全 null 恒等；任一分量声明即非恒等', () {
        expect(const Filter().isIdentity, isTrue);
        expect(Filter.identity.isIdentity, isTrue);
        expect(const Filter(blur: 4).isIdentity, isFalse);
        expect(const Filter(saturate: 1.2).isIdentity, isFalse);
      });

      test('blur 与 blurX/blurY 互斥 assert', () {
        expect(() => Filter(blur: 4, blurX: 2), throwsAssertionError);
        expect(() => Filter(blur: 4, blurY: 2), throwsAssertionError);
        expect(Filter(blurX: 2, blurY: 4), isA<Filter>());
      });
    });

    group('Filter.lerp', () {
      test('null ↔ value：分量从各自 CSS 恒等默认值渐入', () {
        final mid = Filter.lerp(null, const Filter(blur: 10, saturate: 2), 0.5)!;
        expect(mid.blur, 5.0); // blur 恒等值 0
        expect(mid.saturate, 1.5); // saturate 恒等值 1
      });

      test('双侧数值插值', () {
        final mid = Filter.lerp(const Filter(blur: 0), const Filter(blur: 20), 0.25)!;
        expect(mid.blur, 5.0);
      });

      test('双侧 null 分量保持 null（完成态不残留恒等值）', () {
        final mid = Filter.lerp(const Filter(blur: 4), const Filter(blur: 8), 0.5)!;
        expect(mid.blur, 6.0);
        expect(mid.saturate, isNull);
        expect(mid.grayscale, isNull);
      });

      test('identical 短路', () {
        const f = Filter(blur: 4);
        expect(identical(Filter.lerp(f, f, 0.5), f), isTrue);
      });
    });

    group('resolveToImageFilter', () {
      test('恒等滤镜 → null（零开销跳过 layer）', () {
        expect(const Filter().resolveToImageFilter(), isNull);
        // 显式恒等值同样折算为 null。
        expect(const Filter(saturate: 1, brightness: 1, grayscale: 0).resolveToImageFilter(), isNull);
        expect(const Filter(blur: 0).resolveToImageFilter(), isNull);
      });

      test('纯 blur → ImageFilter.blur 等价（sigma 即 CSS blur(x) 数值）', () {
        final resolved = const Filter(blur: 8).resolveToImageFilter();
        expect(resolved, ImageFilter.blur(sigmaX: 8, sigmaY: 8));
      });

      test('各向异性 blurX / blurY', () {
        final resolved = const Filter(blurX: 4, blurY: 12).resolveToImageFilter();
        expect(resolved, ImageFilter.blur(sigmaX: 4, sigmaY: 12));
      });

      test('纯颜色分量 → ColorFilter（非 null）', () {
        expect(const Filter(saturate: 1.4).resolveToImageFilter(), isNotNull);
        expect(const Filter(grayscale: 1).resolveToImageFilter(), isNotNull);
        expect(const Filter(hueRotate: 90).resolveToImageFilter(), isNotNull);
      });

      test('反相、亮度、对比度依次合成，alpha 独立缩放', () {
        final resolved = Filter(invert: 0.25, brightness: 1.5, contrast: 0.5, opacity: 0.3).resolveToImageFilter();
        expect(
          resolved,
          ColorFilter.matrix([
            0.375, 0, 0, 0, 111.5625, //
            0, 0.375, 0, 0, 111.5625,
            0, 0, 0.375, 0, 111.5625,
            0, 0, 0, 0.3, 0,
          ]),
        );
      });

      test('颜色分量保留各自的范围钳制规则', () {
        final resolved = Filter(invert: 2, brightness: -2, contrast: 2, opacity: 2).resolveToImageFilter();
        expect(
          resolved,
          ColorFilter.matrix([
            0, 0, 0, 0, -127.5, //
            0, 0, 0, 0, -127.5,
            0, 0, 0, 0, -127.5,
            0, 0, 0, 1, 0,
          ]),
        );
      });

      test('blur + 颜色分量 → compose 复合（非 null 且非纯 blur）', () {
        final composed = const Filter(blur: 12, saturate: 1.4).resolveToImageFilter();
        expect(composed, isNotNull);
        expect(composed, isNot(ImageFilter.blur(sigmaX: 12, sigmaY: 12)));
      });
    });

    group('cascade 集成', () {
      Widget shell(Widget child) => Directionality(textDirection: TextDirection.ltr, child: child);

      RenderDiv render(WidgetTester tester) => tester.renderObject<RenderDiv>(find.byType(Div).first);

      testWidgets('filter 写入 box', (tester) async {
        const f = Filter(blur: 56);
        await tester.pumpWidget(shell(Div(style: Style(filter: f))));
        expect(render(tester).committedResolvedStyle.box.filter, same(f));
      });

      testWidgets('hover 变体切换 filter（渐入自恒等）', (tester) async {
        await tester.pumpWidget(
          shell(
            const Div(
              style: Style(
                width: 100,
                height: 100,
                bgColor: Color(0xff2196f3),
                onHover: Style(filter: Filter(blur: 6)),
              ),
            ),
          ),
        );
        expect(render(tester).committedResolvedStyle.box.filter, isNull);

        DivElement.from(render(tester))!.setHover(true);
        await tester.pumpAndSettle();

        expect(render(tester).committedResolvedStyle.box.filter, const Filter(blur: 6));
      });

      testWidgets('filter + backdropFilter 同节点共存不 crash', (tester) async {
        await tester.pumpWidget(
          shell(
            const Div(
              style: Style(
                width: 80,
                height: 80,
                bgColor: Color(0x882196f3),
                filter: Filter(saturate: 1.2),
                backdropFilter: Filter(blur: 12),
              ),
            ),
          ),
        );
        final box = render(tester).committedResolvedStyle.box;
        expect(box.filter, const Filter(saturate: 1.2));
        expect(box.backdropFilter, const Filter(blur: 12));
      });
    });
  });

  group('线性渐变值', () {
    const blue = Color(0xff41d1ff);

    const purple = Color(0xffbd34fe);

    group('resolvePoints 几何（CSS 语义）', () {
      void expectOffset(Offset actual, Offset expected) {
        expect(actual.dx, closeTo(expected.dx, 1e-9));
        expect(actual.dy, closeTo(expected.dy, 1e-9));
      }

      test('90deg = 左→右，线长 = 宽', () {
        const g = LinearGradient(angle: 90, colors: [blue, purple]);
        final rect = const Rect.fromLTWH(0, 0, 200, 50);
        final (:begin, :end) = g.resolvePoints(rect);
        expectOffset(begin, const Offset(0, 25));
        expectOffset(end, const Offset(200, 25));
      });

      test('0deg = 下→上，线长 = 高', () {
        const g = LinearGradient(angle: 0, colors: [blue, purple]);
        final rect = const Rect.fromLTWH(0, 0, 200, 50);
        final (:begin, :end) = g.resolvePoints(rect);
        expectOffset(begin, const Offset(100, 50));
        expectOffset(end, const Offset(100, 0));
      });

      test('斜角与宽高比无关：150deg 在宽扁盒上仍显著倾斜', () {
        const g = LinearGradient(angle: 150, colors: [blue, purple]);
        final rect = const Rect.fromLTWH(0, 0, 570, 90);
        final (:begin, :end) = g.resolvePoints(rect);
        final axis = end - begin;
        // 官方 LinearGradient(topLeft→bottomRight) 在此盒上倾角仅 ~9°；
        // CSS 150deg 恒为 60°（相对水平），dy/dx = tan60 ≈ 1.732
        expect(axis.dy / axis.dx, closeTo(1.732, 0.01));
      });

      test('CSS 渐变线长度公式：两对角在轴上的投影恰为 ±L/2', () {
        const g = LinearGradient(angle: 150, colors: [blue, purple]);
        final rect = const Rect.fromLTWH(0, 0, 570, 90);
        final (:begin, :end) = g.resolvePoints(rect);
        final axis = end - begin;
        final len = axis.distance;
        final dir = axis / len;
        double project(Offset corner) {
          final v = corner - rect.center;
          return v.dx * dir.dx + v.dy * dir.dy;
        }

        // 0%/100% 色恰好扫到矩形两对角（150deg 落在 topLeft / bottomRight 对）
        expect(project(rect.topLeft), closeTo(-len / 2, 1e-6));
        expect(project(rect.bottomRight), closeTo(len / 2, 1e-6));
      });

      test('空矩形不抛异常', () {
        const g = LinearGradient(angle: 150, colors: [blue, purple]);
        expect(() => g.createShader(Rect.zero), returnsNormally);
      });
    });

    group('lerp（含 null 端，CSS 口径渐隐）', () {
      const g = LinearGradient(angle: 150, colors: [blue, purple], stops: [0, 0.7]);

      test('null → g：向透明版渐入', () {
        final mid = LinearGradient.lerp(null, g, 0.5)!;
        expect(mid.angle, 150);
        expect(mid.colors.first.a, closeTo(0.5, 0.01));
        expect(mid.stops, [0, 0.7]);
      });

      test('g → null：向透明版渐出', () {
        final mid = LinearGradient.lerp(g, null, 0.75)!;
        expect(mid.colors.last.a, closeTo(0.25, 0.01));
      });

      test('同型两端逐字段插值，且 Gradient.lerp 走同型路径', () {
        const g2 = LinearGradient(angle: 90, colors: [purple, blue], stops: [0, 1]);
        final mid = Gradient.lerp(g, g2, 0.5)! as LinearGradient;
        expect(mid.angle, 120);
        expect(mid.stops, [0, 0.85]);
      });
    });

    test('值相等：同参 const 实例 == 且 hashCode 一致', () {
      const a = LinearGradient(angle: 150, colors: [blue, purple], stops: [0, 0.7]);
      const b = LinearGradient(angle: 150, colors: [blue, purple], stops: [0, 0.7]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('样式合并', () {
    const red = Color(0xFFFF0000);

    const blue = Color(0xFF0000FF);

    group('merge / vars', () {
      test('对象键逐项合并，同名键以后声明为准，空表保留原声明', () {
        final objectKey = Object();
        final symbolKey = Symbol('spacing');
        final base = Style(vars: {'primary': red, objectKey: '原值', symbolKey: 8});
        final other = Style(vars: {'primary': blue, 1: '新增'});

        expect(base.merge(other).vars, {'primary': blue, objectKey: '原值', symbolKey: 8, 1: '新增'});
        expect(base.copyWith(vars: other.vars).vars, same(other.vars));
        expect(base.merge(Style(vars: {})).vars, base.vars);
        expect(base.copyWith().vars, same(base.vars));
        expect(base.copyWith(vars: null).vars, isNull);
        expect(base.vars!['primary'], red, reason: '合并不会修改输入 Map');
      });

      test('copyWith 保留 / 替换 / 置空 vars', () {
        final s = Style(vars: {'x': 1});
        expect(s.copyWith(width: 10).vars, {'x': 1});
        expect(s.copyWith(vars: {'y': 2}).vars, {'y': 2}, reason: '复制始终整字段替换');
        expect(s.copyWith(vars: {'x': 9}).vars, {'x': 9}, reason: '同名 key 后表覆前表');
        expect(s.copyWith(vars: null).vars, isNull, reason: '显式 null 清表');
      });

      test('merge：other 声明则逐 key 并集、未声明则保留 this', () {
        final base = Style(vars: {'x': 1});
        expect(base.merge(Style(vars: {'y': 2})).vars, {
          'x': 1,
          'y': 2,
        }, reason: 'CSS custom properties 口径:逐 key 并集,同名 key other 胜出');
        expect(base.merge(Style(width: 10)).vars, {'x': 1}, reason: 'other 未声明 → 保留 this');
      });

      test('props 含 vars（等值判定）', () {
        final a = Style(vars: {'x': 1});
        final b = Style(vars: {'x': 1});
        final c = Style(vars: {'x': 2});
        expect(a == b, isTrue);
        expect(a == c, isFalse);
      });
    });

    group('merge / transitions 整体替换(护栏)', () {
      test('other 声明即整表覆前表,不做拼接', () {
        const base = Style(transition: [Transition.all(Duration(milliseconds: 100))]);
        const other = Style(transition: [Transition.field(TransitionField.width, Duration(milliseconds: 200))]);
        final merged = base.merge(other);
        expect(merged.transition!.length, 1, reason: '整体替换而非拼接');
        expect(identical(merged.transition, other.transition), isTrue);
        // other 未声明 → 保留 base
        expect(identical(base.merge(const Style(width: 1)).transition, base.transition), isTrue);
      });
    });

    group('merge / 嵌套变体深合并', () {
      test('onHover 深合并,base 未覆盖字段保留', () {
        const base = Style(onHover: Style(bgColor: red, width: 10));
        const other = Style(onHover: Style(bgColor: blue));
        final merged = base.merge(other);
        expect(merged.onHover!.bgColor, blue);
        expect(merged.onHover!.width, 10);
      });

      test('selected 参与值比较，支持深合并和显式清除', () {
        const base = Style(onSelected: Style(bgColor: red, width: 10));
        const other = Style(onSelected: Style(bgColor: blue));
        final merged = base.merge(other);
        expect(base, isNot(other));
        expect(merged.onSelected, const Style(bgColor: blue, width: 10));
        expect(merged.copyWith(onSelected: null).onSelected, isNull);
      });
    });
  });

  group('字段元数据', () {
    group('字段表完整性', () {
      test('52 个字段分别落在唯一的快照组中，枚举顺序调整不能改变分组', () {
        const text = <TransitionField>{
          .color,
          .fontSize,
          .fontWeight,
          .fontStyle,
          .fontFamily,
          .lineHeight,
          .letterSpacing,
          .wordSpacing,
          .textAlign,
          .textShadow,
          .textDecorationLine,
          .textDecorationColor,
          .textDecorationStyle,
          .textDecorationThickness,
          .fontFamilyFallback,
          .fontFeatureSettings,
          .textBackgroundColor,
          .softWrap,
          .textOverflow,
          .maxLines,
          .fontVariationSettings,
        };
        const inherited = <TransitionField>{.direction, .cursor, .pointerEvents, .iconSize, .iconColor};
        expect(textGroupMask.fields, unorderedEquals(text));
        expect(inheritedBoxGroupMask.fields, unorderedEquals(inherited));
        expect(
          boxGroupMask.fields,
          unorderedEquals(TransitionField.values.toSet().difference({...text, ...inherited})),
        );
      });

      test('所有不能补间的字段都明确选用离散切换，其他字段不能误用 step', () {
        const discrete = <TransitionField>{
          .fontStyle,
          .fontFamily,
          .textAlign,
          .textDecorationLine,
          .textDecorationStyle,
          .fontFamilyFallback,
          .fontFeatureSettings,
          .softWrap,
          .textOverflow,
          .maxLines,
          .fontVariationSettings,
          .direction,
          .cursor,
          .pointerEvents,
          .clipPath,
          .clipBehavior,
          .backgroundImage,
        };
        expect(TransitionField.values.where((f) => f.isDiscrete), unorderedEquals(discrete));
      });

      test('每个声明字段按旧版合同覆盖、退出、继承、清空并精确标记变化', () {
        final declarations = Style(
          color: const .new(0xff123456),
          fontSize: 21,
          fontWeight: .w700,
          fontStyle: .italic,
          fontFamily: 'Ahem',
          fontFamilyFallback: const ['Roboto'],
          lineHeight: 1.6,
          letterSpacing: 1,
          wordSpacing: 2,
          fontFeatureSettings: const [.tabularFigures()],
          fontVariationSettings: const [.new('wght', 550)],
          textAlign: .right,
          textShadow: const [.new(blurRadius: 1)],
          textDecorationLine: .underline,
          textDecorationColor: const .new(0xff223344),
          textDecorationStyle: .dotted,
          textDecorationThickness: 3,
          textBackgroundColor: const .new(0xff445566),
          softWrap: false,
          textOverflow: .ellipsis,
          maxLines: 4,
          direction: .rtl,
          cursor: SystemMouseCursors.click,
          pointerEvents: .none,
          iconSize: 24,
          iconColor: const .new(0xff334455),
          width: const Dimension.pixels(120),
          height: const Dimension.pixels(60),
          widthFactor: 0.6,
          heightFactor: 0.8,
          bgColor: const .new(0xff556677),
          padding: const .all(8),
          margin: const .all(5),
          alignment: .center,
          border: const .all(borderWidth: 2),
          borderRadius: .circular(6),
          boxShadow: const [.new(blurRadius: 4)],
          minWidth: const Dimension.pixels(80),
          maxWidth: const Dimension.pixels(180),
          minHeight: const Dimension.pixels(40),
          maxHeight: const Dimension.pixels(90),
          opacity: 0.75,
          transform: .rotate(.2),
          transformOrigin: .topLeft,
          clipBehavior: .antiAlias,
          gradient: const flutter.LinearGradient(colors: [.new(0xff112233), .new(0xff223344)]),
          backgroundImage: const .new(image: _FakeImageProvider()),
          outline: const .new(outlineWidth: 1),
          aspectRatio: 1.3,
          filter: const .new(blur: 2),
          backdropFilter: const .new(blur: 5),
        );
        // 先直接求目标，再取完整字段表。反过来会让测试跳过首次直接写入。
        final direct = StyleEngin.evaluate(style: declarations, parent: null, state: 0);
        final clip = Style(clipPath: const _OvalClipper());
        final clipped = StyleEngin.evaluate(style: clip, parent: null, state: 0);
        // 整盒复用依赖字段顺序。每一项的值再用旧的逐字段读法独立核对。
        expect(
          StyleSpec.of(declarations).declarations.map((e) => e.$1),
          orderedEquals(TransitionField.values.where((field) => field != .clipPath)),
        );
        for (final field in TransitionField.values) {
          // clipPath 与 borderRadius 不能出现在同一份声明中。
          final style = field == .clipPath ? clip : declarations;
          final resolved = field == .clipPath ? clipped : direct;
          final value = switch (field) {
            .color => style.color,
            .fontSize => style.fontSize,
            .fontWeight => style.fontWeight,
            .fontStyle => style.fontStyle,
            .fontFamily => style.fontFamily,
            .lineHeight => style.lineHeight,
            .letterSpacing => style.letterSpacing,
            .wordSpacing => style.wordSpacing,
            .textAlign => style.textAlign,
            .textShadow => style.textShadow,
            .textDecorationLine => style.textDecorationLine,
            .textDecorationColor => style.textDecorationColor,
            .textDecorationStyle => style.textDecorationStyle,
            .textDecorationThickness => style.textDecorationThickness,
            .fontFamilyFallback => style.fontFamilyFallback,
            .fontFeatureSettings => style.fontFeatureSettings,
            .textBackgroundColor => style.textBackgroundColor,
            .softWrap => style.softWrap,
            .textOverflow => style.textOverflow,
            .maxLines => style.maxLines,
            .fontVariationSettings => style.fontVariationSettings,
            .direction => style.direction,
            .cursor => style.cursor,
            .pointerEvents => style.pointerEvents,
            .iconSize => style.iconSize,
            .iconColor => style.iconColor,
            .width => style.width,
            .height => style.height,
            .widthFactor => style.widthFactor,
            .heightFactor => style.heightFactor,
            .bgColor => style.bgColor,
            .padding => style.padding,
            .margin => style.margin,
            .alignment => style.alignment,
            .border => style.border,
            .borderRadius => style.borderRadius,
            .clipPath => style.clipPath,
            .boxShadow => style.boxShadow,
            .minWidth => style.minWidth,
            .maxWidth => style.maxWidth,
            .minHeight => style.minHeight,
            .maxHeight => style.maxHeight,
            .opacity => style.opacity,
            .transform => style.transform,
            .transformOrigin => style.transformOrigin,
            .clipBehavior => style.clipBehavior,
            .gradient => style.gradient,
            .backgroundImage => style.backgroundImage,
            .outline => style.outline,
            .aspectRatio => style.aspectRatio,
            .filter => style.filter,
            .backdropFilter => style.backdropFilter,
          };
          expect(value, isNotNull, reason: '请补充 ${field.name} 的测试值');
          final entry = StyleSpec.of(style).declarations.singleWhere((e) => e.$1 == field);
          expect(entry.$2, value, reason: '${field.name} 声明提取错误');
          expect(field.read(resolved), value, reason: '${field.name} 解析错误');

          // 固定 7b31313 的 (继承、布局、绘制) 合同，不用待测字段表反推预期。
          // 新增字段必须先决定刷新范围，不能默认为“不处理”。
          final expected = switch (field) {
            .color ||
            .textShadow ||
            .textDecorationColor ||
            .textDecorationStyle ||
            .textDecorationThickness ||
            .iconColor => (true, false, true),
            .fontSize ||
            .fontWeight ||
            .fontStyle ||
            .fontFamily ||
            .lineHeight ||
            .letterSpacing ||
            .wordSpacing ||
            .textAlign ||
            .fontFamilyFallback ||
            .fontFeatureSettings ||
            .fontVariationSettings ||
            .direction ||
            .iconSize => (true, true, false),
            .cursor || .pointerEvents => (true, false, false),
            .textDecorationLine ||
            .textBackgroundColor ||
            .bgColor ||
            .border ||
            .borderRadius ||
            .clipPath ||
            .boxShadow ||
            .opacity ||
            .transform ||
            .transformOrigin ||
            .clipBehavior ||
            .gradient ||
            .backgroundImage ||
            .outline ||
            .filter ||
            .backdropFilter => (false, false, true),
            .softWrap ||
            .maxLines ||
            .width ||
            .height ||
            .widthFactor ||
            .heightFactor ||
            .padding ||
            .margin ||
            .alignment ||
            .minWidth ||
            .maxWidth ||
            .minHeight ||
            .maxHeight ||
            .aspectRatio => (false, true, false),
            .textOverflow => (false, true, true),
          };
          expect((field.isInherited, field.affectsLayout, field.affectsPaint), expected, reason: field.name);
          // 每次仅写一个属性，防止其他非空字段遮蔽缺失的结构标志。
          if (field.isBoxField) {
            final builder = ResolvedStyleBuilder.empty();
            field.write(builder, entry.$2);
            final box = builder.build().box;
            final sizing = expected.$2 && field != .width && field != .height && field != .alignment;
            final effects = expected.$3 && field != .bgColor && field != .transformOrigin;
            expect((box.hasSizingModifiers, box.hasEffects), (sizing, effects), reason: field.name);
          }
          final variant = Style(onHover: style);
          final active = StyleEngin.resolveWith(variant, brightness: .light, breakpointWidth: 640, hovered: true);
          final idle = StyleEngin.resolveWith(variant, brightness: .light, breakpointWidth: 640);
          final child = StyleEngin.resolveWith(null, brightness: .light, breakpointWidth: 640, parent: active);
          expect(active, resolved, reason: '直接写入和变体覆盖的完整结果应相等');
          expect(field.read(active), value, reason: '状态覆盖 ${field.name}');
          expect(field.read(idle), field.read(.initial), reason: '状态退出 ${field.name}');
          expect(field.read(child), expected.$1 ? value : field.read(.initial), reason: '继承 ${field.name}');
          expect(FieldSpecs.diff(resolved, active), FieldMask.empty, reason: '等值 ${field.name}');

          final builder = ResolvedStyleBuilder.fromExisting(resolved);
          field.write(builder, null);
          final cleared = builder.build();
          final bit = FieldMask.bit(field.index);
          expect(FieldSpecs.diff(resolved, cleared), bit, reason: '移除 ${field.name}');
          expect(FieldSpecs.diff(cleared, resolved), bit, reason: '恢复 ${field.name}');
          for (final other in TransitionField.values) {
            expect(
              other.read(cleared),
              other == field ? isNull : other.read(resolved),
              reason: '清空 ${field.name} 后 ${other.name} 不符合预期',
            );
          }
        }
      });
    });

    group('paint-only 关键不变量（防 cascade 路由把 paint-only 误改 layout）', () {
      test('color: inherit + paint，NOT layout', () {
        const spec = TransitionField.color;
        expect(spec.isInherited, isTrue);
        expect(spec.affectsPaint, isTrue);
        expect(spec.affectsLayout, isFalse, reason: 'color 必须是 paint-only —— 本重构最核心的不变量');
      });
    });

    group('layout-affecting 关键不变量', () {
      test('字体 metrics 都是 inherit + layout', () {
        const metricFields = [
          TransitionField.fontSize,
          TransitionField.fontWeight,
          TransitionField.fontStyle,
          TransitionField.fontFamily,
          TransitionField.lineHeight,
          TransitionField.letterSpacing,
          TransitionField.wordSpacing,
          TransitionField.textAlign,
        ];
        for (final f in metricFields) {
          expect(f.isInherited, isTrue, reason: '${f.name} 应继承');
          expect(f.affectsLayout, isTrue, reason: '${f.name} 字体度量变化必须 relayout');
        }
      });

      test('overflow: layout + paint 双通道', () {
        const spec = TransitionField.textOverflow;
        expect(spec.affectsLayout, isTrue);
        expect(spec.affectsPaint, isTrue);
        expect(spec.isInherited, isFalse);
      });

      test('textDirection: 跨 InheritedBox 组的 inherit + layout', () {
        const spec = TransitionField.direction;
        expect(spec.isInherited, isTrue);
        expect(spec.affectsLayout, isTrue);
      });
    });

    group('特殊 damage 形态', () {
      test('cursor: inherit only（NO layout、NO paint）', () {
        const spec = TransitionField.cursor;
        expect(spec.isInherited, isTrue);
        expect(spec.affectsLayout, isFalse);
        expect(spec.affectsPaint, isFalse);
      });
    });
  });

  group('图标字段', () {
    RenderDiv findFirstRender(WidgetTester tester) => tester.renderObject<RenderDiv>(find.byType(Div).first);

    const glyph = IconData(0xe716, fontFamily: 'MaterialIcons');

    group('pure 载荷默认（顺序隔离验证）', () {
      testWidgets('无声明时图标吃引擎默认 24/次级灰，不回落文本通道', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(fontSize: 14, color: Color(0xff000000)),
              child: glyph,
            ),
          ),
        );
        final r = findFirstRender(tester);
        final span = ((r.content as TextEngine?)?.painterForTest.text) as TextSpan?;
        expect(span!.style!.fontSize, 24, reason: 'InheritedBox.initial.iconSize 默认');
        expect(span.style!.color, const Color(0xff909399), reason: 'InheritedBox.initial.iconColor 默认');
        expect(span.style!.fontFamily, 'MaterialIcons');
      });
    });

    group('iconSize / iconColor 声明与继承', () {
      testWidgets('cascade 出字段写入 inheritedBox', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(iconSize: 20, iconColor: Color(0xff909399), fontSize: 14, color: Color(0xff000000)),
              child: '图标',
            ),
          ),
        );
        final r = findFirstRender(tester);
        expect(r.committedResolvedStyle.inheritedBox.iconSize, 20);
        expect(r.committedResolvedStyle.inheritedBox.iconColor, const Color(0xff909399));
      });

      testWidgets('子未声明时沿 render 树继承父值', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(iconSize: 24, iconColor: Color(0xffdcdfe6)),
              child: Div(child: '子文本'),
            ),
          ),
        );
        final r = findFirstRender(tester);
        // 只有根 Div 一个节点有 committedStyle（子 Div 是 inline run）
        expect(r.committedResolvedStyle.inheritedBox.iconSize, 24);
      });
    });

    group('pure 载荷渲染注入', () {
      testWidgets('IconData glyph 用 iconSize/iconColor 覆盖 fontSize/color', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(fontSize: 14, color: Color(0xff000000), iconSize: 24, iconColor: Color(0xff409eff)),
              child: glyph,
            ),
          ),
        );
        final r = findFirstRender(tester);
        final span = ((r.content as TextEngine?)?.painterForTest.text) as TextSpan?;
        expect(span, isNotNull);
        expect(span!.text, String.fromCharCode(0xe716));
        expect(span.style!.fontSize, 24);
        expect(span.style!.color, const Color(0xff409eff));
        expect(span.style!.fontFamily, 'MaterialIcons');
      });
    });

    group('状态变体', () {
      testWidgets('onHover 变体可覆盖 iconColor', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(
                iconSize: 18,
                iconColor: Color(0xff909399),
                onHover: Style(iconColor: Color(0xffff0000)),
              ),
              child: glyph,
            ),
          ),
        );
        final r = findFirstRender(tester);
        final hover = r.committedResolvedStyle.inheritedBox;
        expect(hover.iconColor, const Color(0xff909399));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byType(Div)));
        await tester.pumpAndSettle();
        expect((((r.content as TextEngine?)?.painterForTest.text) as TextSpan).style!.color, Color(0xffff0000));
        await mouse.removePointer();
      });

      testWidgets('父节点 iconColor 过渡驱动后代实际 glyph，中间帧与退出颜色正确', (tester) async {
        final iconKey = GlobalKey();
        final hostKey = GlobalKey();
        await tester.pumpWidget(
          _semanticsFreeApp(
            Div(
              key: hostKey,
              style: Style(
                width: 30,
                height: 30,
                alignment: .center,
                iconSize: 16,
                iconColor: Color(0xff000000),
                onHover: Style(iconColor: Color(0xffffffff)),
                transition: [Transition.field(.iconColor, Duration(milliseconds: 200), Curves.linear)],
              ),
              child: Div(key: iconKey, child: glyph),
            ),
          ),
        );
        final r = tester.renderObject<RenderDiv>(find.byKey(iconKey));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byKey(hostKey)));
        await tester.pump();
        await tester.pump(Duration(milliseconds: 100));
        final middle = (((r.content as TextEngine?)?.painterForTest.text) as TextSpan).style!.color!;
        expect(middle.r, inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
        expect((((r.content as TextEngine?)?.painterForTest.text) as TextSpan).style!.color, Color(0xffffffff));
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect((((r.content as TextEngine?)?.painterForTest.text) as TextSpan).style!.color, Color(0xff000000));
        await mouse.removePointer();
      });
    });

    group('富文本混排', () {
      testWidgets('数组里的 IconData run 使用图标通道', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(fontSize: 14, iconSize: 22, iconColor: Color(0xff67c23a)),
              child: <Object>['前文', glyph],
            ),
          ),
        );
        final r = findFirstRender(tester);
        final span = ((r.content as TextEngine?)?.painterForTest.text) as TextSpan?;
        expect(span, isNotNull);
        final children = span!.children!;
        expect(children, hasLength(2));
        // 非方向字体图标已直接进入段落字形，不增加行内 Widget；图标通道的全部样式仍需保留。
        expect(children[1], isA<TextSpan>());
        final iconSpan = children[1] as TextSpan;
        expect(iconSpan.text, String.fromCharCode(0xe716));
        expect(iconSpan.style!.fontSize, 22);
        expect(iconSpan.style!.color, const Color(0xff67c23a));
        expect(iconSpan.style!.fontFamily, 'MaterialIcons');
      });
    });
  });

  group('数值解析', () {
    test('copyWith 接受整数数字并保持显式 null 清空语义', () {
      const base = Style(fontSize: 20);
      final copied = base.copyWith(fontSize: 14, iconSize: 16, opacity: 1, widthFactor: 1);
      expect(copied.fontSize, isA<double>());
      expect(copied.fontSize, 14.0);
      expect(copied.iconSize, 16.0);
      expect(copied.opacity, 1.0);
      expect(copied.widthFactor, 1.0);
      expect(copied.copyWith(fontSize: null).fontSize, isNull);
      expect(copied.copyWith().fontSize, 14.0);
    });

    ResolvedStyle emit(TransitionField field, Object? value) {
      final b = ResolvedStyleBuilder.fromExisting(ResolvedStyle.initial);
      field.write(b, value);
      return b.build();
    }

    group('double slot（fontSize / opacity / aspectRatio 等）', () {
      test('int → double（toDouble） - 数值等价', () {
        final r = emit(TransitionField.fontSize, 16);
        expect(r.textStyle.fontSize, 16.0);
        expect(r.textStyle.fontSize, isA<num>());
      });

      test('double 直通', () {
        final r = emit(TransitionField.fontSize, 14.5);
        expect(r.textStyle.fontSize, 14.5);
      });

      test('null → null（未声明）', () {
        final r = emit(TransitionField.fontSize, null);
        expect(r.textStyle.fontSize, isNull);
      });

      test("百分号字符串（非 var-ref）→ assert（debug）+ null（release/兜底）", () {
        _expectDebugAssert(() => emit(TransitionField.fontSize, '50%'));
      });
    });

    group('int slot（maxLines）', () {
      test('int 直通', () {
        final r = emit(TransitionField.maxLines, 3);
        expect(r.maxLines, 3);
      });

      test('null → null', () {
        final r = emit(TransitionField.maxLines, null);
        expect(r.maxLines, isNull);
      });

      test('double 3.5 → assert（int 槽拒非整数）', () {
        _expectDebugAssert(() => emit(TransitionField.maxLines, 3.5));
      });

      test('非 var-ref 字符串 → assert', () {
        _expectDebugAssert(() => emit(TransitionField.maxLines, 'bad'));
      });
    });

    group('dimension slot（width / height / min* / max*）', () {
      test('num → Dimension.pixels', () {
        final r = emit(TransitionField.width, 80);
        expect(r.box.width, const Dimension.pixels(80));
      });

      test('"50%" → Dimension.percent', () {
        final r = emit(TransitionField.width, '50%');
        expect(r.box.width, const Dimension.percent(50));
      });

      test('Dimension 直通', () {
        final r = emit(TransitionField.width, const Dimension.pixels(120));
        expect(r.box.width, const Dimension.pixels(120));
      });

      test('null → null', () {
        final r = emit(TransitionField.width, null);
        expect(r.box.width, isNull);
      });

      test('垃圾字符串 → null（容错，与既有 Dimension.parse 口径一致）', () {
        final r = emit(TransitionField.width, 'bad');
        expect(r.box.width, isNull);
      });
    });

    group('归一化对 aspectRatio（double slot）', () {
      test('数值直通，非法字符串被拒绝', () {
        expect(emit(TransitionField.aspectRatio, 1.5).box.aspectRatio, 1.5);
        _expectDebugAssert(() => emit(TransitionField.aspectRatio, '2:1'));
      });
    });

    group('归一化对尺寸 factor（double slot）', () {
      test('num 转 double，非法字符串被拒绝', () {
        expect(emit(TransitionField.widthFactor, 1).box.widthFactor, 1.0);
        expect(emit(TransitionField.heightFactor, .5).box.heightFactor, .5);
        _expectDebugAssert(() => emit(TransitionField.heightFactor, '50%'));
      });
    });
  });

  group('文字扩展字段', () {
    RenderDiv findFirstRender(WidgetTester tester) => tester.renderObject<RenderDiv>(find.byType(Div));

    group('fontVariationSettings 字段', () {
      testWidgets('本地可变轴列表保留顺序', (tester) async {
        const variations = <ui.FontVariation>[ui.FontVariation('wght', 600), ui.FontVariation('wdth', 110)];
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(fontSize: 14, fontFamily: 'Roboto Flex', fontVariationSettings: variations),
              child: 'variable',
            ),
          ),
        );
        final r = findFirstRender(tester);
        final cascaded = r.committedResolvedStyle.textStyle.fontVariations;
        expect(cascaded, hasLength(2));
        expect(cascaded![0].axis, 'wght');
        expect(cascaded[0].value, 600);
        expect(cascaded[1].axis, 'wdth');
      });
    });

    group('leadingDistribution 字段', () {
      testWidgets('本地 leadingDistribution 保持声明值', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(
                fontSize: 14,
                lineHeight: 2.0,
                textOptions: TextOptions(leadingDistribution: TextLeadingDistribution.even),
              ),
              child: 'leading even',
            ),
          ),
        );
        final r = findFirstRender(tester);
        expect(r.committedResolvedStyle.textOptions?.leadingDistribution, TextLeadingDistribution.even);
      });
    });

    group('textBaseline 字段', () {
      testWidgets('本地 textBaseline 保持声明值', (tester) async {
        await tester.pumpWidget(
          _semanticsFreeApp(
            const Div(
              style: Style(fontSize: 14, textOptions: TextOptions(textBaseline: TextBaseline.ideographic)),
              child: 'baseline 中',
            ),
          ),
        );
        final r = findFirstRender(tester);
        expect(r.committedResolvedStyle.textOptions?.textBaseline, TextBaseline.ideographic);
      });
    });
  });

  group('盒解析值', () {
    group('Box', () {
      test('initial 全 null', () {
        expect(ResolvedBox.initial.width, isNull);
        expect(ResolvedBox.initial.height, isNull);
        expect(ResolvedBox.initial.bgColor, isNull);
      });

      test('缓冲提交 独立写入 width / height / bgColor', () {
        final buf = BoxStyleBuffer()
          ..width = Dimension.parse(100)
          ..height = Dimension.parse(50)
          ..bgColor = const Color(0xFFFF0000);
        final s = buf.build();

        expect(s.width, const Dimension.pixels(100));
        expect(s.height, const Dimension.pixels(50));
        expect(s.bgColor, const Color(0xFFFF0000));
        // 未写入的字段仍是 initial
        expect(s.padding, isNull);
        expect(s.border, isNull);
      });

      test('缓冲提交：写入相同值触发等值短路，返回 base', () {
        const base = ResolvedBox(width: Dimension.pixels(100));
        final buf = BoxStyleBuffer(base)..width = Dimension.parse(100);
        final after = buf.build();
        expect(identical(after, base), isTrue, reason: '所有字段与 base 相等 → 返回 base');
      });

      test('缓冲提交：未写任何字段直接返回 base', () {
        const base = ResolvedBox(width: Dimension.pixels(100));
        final after = BoxStyleBuffer(base).build();
        expect(identical(after, base), isTrue);
      });

      test('== / hashCode', () {
        const a = ResolvedBox(width: Dimension.pixels(100), height: Dimension.pixels(50), bgColor: Color(0xFFFF0000));
        const b = ResolvedBox(width: Dimension.pixels(100), height: Dimension.pixels(50), bgColor: Color(0xFFFF0000));
        const c = ResolvedBox(width: Dimension.pixels(101), height: Dimension.pixels(50), bgColor: Color(0xFFFF0000));
        expect(a, b);
        expect(a.hashCode, b.hashCode);
        expect(a, isNot(c));
      });
    });
  });

  group('解析值构建器', () {
    group('ResolvedStyleBuilder.empty', () {
      test('build 等价 initial', () {
        final b = ResolvedStyleBuilder.empty();
        final s = b.build();
        expect(s, ResolvedStyle.initial);
      });

      test('写入后 build 反映变化', () {
        final b = ResolvedStyleBuilder.empty()
          ..text.color = const Color(0xFFFF0000)
          ..text.fontSize = 16
          ..box.width = const Dimension.pixels(100)
          ..box.bgColor = const Color(0xFFFFFFFF);
        final s = b.build();
        expect(s.textStyle.color, const Color(0xFFFF0000));
        expect(s.textStyle.fontSize, 16);
        expect(s.box.width, const Dimension.pixels(100));
        expect(s.box.bgColor, const Color(0xFFFFFFFF));
      });
    });

    group('ResolvedStyleBuilder.fromParent — 关键 identical 共享', () {
      test('未写入任何字段时三组都 identical 父', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(direction: TextDirection.ltr),
          box: ResolvedBox(width: Dimension.pixels(100)),
        );
        final b = ResolvedStyleBuilder.fromParent(parent);

        final out = b.build();
        expect(identical(out.textStyle, parent.textStyle), isTrue);
        expect(identical(out.inheritedBox, parent.inheritedBox), isTrue);
        // box 不借父，是 initial
        expect(identical(out.box, ResolvedBox.initial), isTrue);
      });

      test('写入 textStyle 字段后断 identical', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(),
          box: ResolvedBox(),
        );
        final b = ResolvedStyleBuilder.fromParent(parent)..text.color = const Color(0xFF00FF00);

        final out = b.build();
        expect(identical(out.textStyle, parent.textStyle), isFalse);
        expect(identical(out.inheritedBox, parent.inheritedBox), isTrue);
        expect(out.textStyle.color, const Color(0xFF00FF00));
      });

      test('写入 textStyle 字段同值时 identical 保持（buffer 同值短路）', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(),
          box: ResolvedBox(),
        );
        final b = ResolvedStyleBuilder.fromParent(parent)..text.color = const Color(0xFFFF0000); // 同值

        final out = b.build();
        expect(identical(out.textStyle, parent.textStyle), isTrue);
      });

      test('写入 inheritedBox 字段独立断开 identical', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(direction: TextDirection.ltr),
          box: ResolvedBox(),
        );
        final b = ResolvedStyleBuilder.fromParent(parent)..inheritedBox.cursor = SystemMouseCursors.click;

        final out = b.build();
        expect(identical(out.textStyle, parent.textStyle), isTrue);
        expect(identical(out.inheritedBox, parent.inheritedBox), isFalse);
        expect(out.inheritedBox.cursor, SystemMouseCursors.click);
        expect(out.inheritedBox.direction, TextDirection.ltr, reason: '原 textDirection 必须保留');
      });

      test('写入 box 字段不影响任何继承组', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(direction: TextDirection.ltr),
          box: ResolvedBox(width: Dimension.pixels(100)),
        );
        final b = ResolvedStyleBuilder.fromParent(parent)..box.width = const Dimension.pixels(200);

        final out = b.build();
        expect(identical(out.textStyle, parent.textStyle), isTrue);
        expect(identical(out.inheritedBox, parent.inheritedBox), isTrue);
        // box 不继承，写入 200 应生效，旧 100 不保留
        expect(out.box.width, const Dimension.pixels(200));
      });
    });
  });

  group('盒继承值', () {
    group('InheritedBox', () {
      test('initial 全 null', () {
        expect(InheritedBox.initial.direction, isNull);
        expect(InheritedBox.initial.cursor, isNull);
      });

      test('缓冲提交 独立写入 textDirection / cursor', () {
        final buf = InheritedBoxStyleBuffer()
          ..direction = TextDirection.ltr
          ..cursor = SystemMouseCursors.click;
        final s = buf.build();
        expect(s.direction, TextDirection.ltr);
        expect(s.cursor, SystemMouseCursors.click);
      });

      test('缓冲提交：写入相同值触发等值短路，返回 base', () {
        const base = InheritedBox(direction: TextDirection.ltr);
        final buf = InheritedBoxStyleBuffer(base)..direction = TextDirection.ltr;
        final after = buf.build();
        expect(identical(after, base), isTrue);
      });

      test('== / hashCode', () {
        const a = InheritedBox(direction: TextDirection.ltr, cursor: SystemMouseCursors.click);
        const b = InheritedBox(direction: TextDirection.ltr, cursor: SystemMouseCursors.click);
        const c = InheritedBox(direction: TextDirection.rtl, cursor: SystemMouseCursors.click);
        expect(a, b);
        expect(a.hashCode, b.hashCode);
        expect(a, isNot(c));
      });
    });
  });

  group('Flutter TextStyle 的级联', () {
    test('独立写入 color 返回新对象，只改变 color', () {
      const before = TextStyle(fontSize: 16);
      final builder = ResolvedStyleBuilder.fromExisting(const ResolvedStyle(textStyle: before));
      final after = (builder..text.color = const Color(0xFFFF0000)).build().textStyle;
      expect(after, isNot(same(before)));
      expect(after.color, const Color(0xFFFF0000));
      expect(after.fontSize, 16);
    });

    test('写入相同颜色时保留原有引用', () {
      const before = ResolvedStyle(textStyle: TextStyle(color: Color(0xFFFF0000)));
      final builder = ResolvedStyleBuilder.fromExisting(before)..text.color = before.textStyle.color;
      expect(builder.build().textStyle, same(before.textStyle));
    });

    test('写入相同字号时保留原有引用', () {
      const before = ResolvedStyle(textStyle: TextStyle(fontSize: 16));
      final builder = ResolvedStyleBuilder.fromExisting(before)..text.fontSize = 16;
      expect(builder.build().textStyle, same(before.textStyle));
    });

    test('显式写 null 能清除原有值', () {
      const before = ResolvedStyle(textStyle: TextStyle(color: Color(0xFFFF0000)));
      final builder = ResolvedStyleBuilder.fromExisting(before)..text.color = null;
      final after = builder.build().textStyle;
      expect(after.color, isNull);
      expect(after, isNot(same(before.textStyle)));
    });

    test('多轮写入不会污染之前的快照', () {
      const start = ResolvedStyle.initial;
      final a = (ResolvedStyleBuilder.fromExisting(start)..text.color = const Color(0xFFFF0000)).build();
      final b = (ResolvedStyleBuilder.fromExisting(a)..text.fontSize = 20).build();
      expect(start.textStyle.color, const Color(0xff000000));
      expect(start.textStyle.fontSize, 15);
      expect(a.textStyle.color, const Color(0xFFFF0000));
      expect(a.textStyle.fontSize, 15);
      expect(b.textStyle.color, const Color(0xFFFF0000));
      expect(b.textStyle.fontSize, 20);
    });

    test('有局部装饰时仍复用文字样式，子节点只接收可继承字段', () {
      const parent = ResolvedStyle(
        textStyle: TextStyle(
          color: Color(0xFFFF0000),
          fontSize: 20,
          decorationColor: Color(0xFF0000FF),
          decorationThickness: 2,
          letterSpacing: 0.5,
        ),
        textAlign: TextAlign.right,
        textDecorationLine: TextDecoration.underline,
        textBackgroundColor: Color(0xFFFFFF00),
        softWrap: false,
        textOverflow: TextOverflow.ellipsis,
        maxLines: 1,
      );
      final child = ResolvedStyleBuilder.fromParent(parent).build();
      expect(child.textStyle, same(parent.textStyle));
      expect(child.textStyle.decorationColor, const Color(0xFF0000FF));
      expect(child.textStyle.decorationThickness, 2);
      expect(child.textAlign, TextAlign.right);
      expect(child.textDecorationLine, isNull);
      expect(child.textBackgroundColor, isNull);
      expect(child.softWrap, isNull);
      expect(child.textOverflow, isNull);
      expect(child.maxLines, isNull);
      expect(child.effectiveTextStyle(), same(parent.textStyle));
      expect(parent.effectiveTextStyle().decoration, TextDecoration.underline);
      expect(parent.effectiveTextStyle().backgroundColor, const Color(0xFFFFFF00));
    });

    test('没有局部配置时排版直接使用父级样式', () {
      const parent = ResolvedStyle(textStyle: TextStyle(color: Color(0xFFFF0000), fontSize: 20));
      final child = ResolvedStyleBuilder.fromParent(parent).build();
      expect(child.effectiveTextStyle(), same(parent.textStyle));
    });

    test('按文字属性比较解析值', () {
      const a = ResolvedStyle(textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w400));
      const b = ResolvedStyle(textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w400));
      const c = ResolvedStyle(textStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w400));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });

    test('文字阴影列表按内容比较', () {
      final a = ResolvedStyle(
        textStyle: TextStyle(shadows: [const Shadow(blurRadius: 1), const Shadow(blurRadius: 2)]),
      );
      final b = ResolvedStyle(
        textStyle: TextStyle(shadows: [const Shadow(blurRadius: 1), const Shadow(blurRadius: 2)]),
      );
      const c = ResolvedStyle(textStyle: TextStyle(shadows: [Shadow(blurRadius: 1), Shadow(blurRadius: 3)]));
      expect(a, b);
      expect(a, isNot(c));
    });

    test('批量写入字体、段落和局部装饰', () {
      final builder = ResolvedStyleBuilder.empty()
        ..text.color = const Color(0xFF000000)
        ..text.fontSize = 16.0
        ..text.fontWeight = FontWeight.bold
        ..text.fontStyle = FontStyle.italic
        ..text.fontFamily = 'Roboto'
        ..text.height = 1.5
        ..text.letterSpacing = 0.5
        ..text.wordSpacing = 1.0
        ..textAlign = TextAlign.center
        ..text.shadows = const [Shadow(blurRadius: 2)]
        ..textDecorationLine = TextDecoration.underline
        ..textBackgroundColor = const Color(0xFFFFFF00)
        ..softWrap = false
        ..textOverflow = TextOverflow.ellipsis
        ..maxLines = 2;
      final result = builder.build();
      final text = result.textStyle;
      expect(text.color, const Color(0xFF000000));
      expect(text.fontSize, 16);
      expect(text.fontWeight, FontWeight.bold);
      expect(text.fontStyle, FontStyle.italic);
      expect(text.fontFamily, 'Roboto');
      expect(text.height, 1.5);
      expect(text.letterSpacing, 0.5);
      expect(text.wordSpacing, 1.0);
      expect(text.shadows, hasLength(1));
      expect(result.textAlign, TextAlign.center);
      expect(result.textDecorationLine, TextDecoration.underline);
      expect(result.textBackgroundColor, const Color(0xFFFFFF00));
      expect(result.softWrap, isFalse);
      expect(result.textOverflow, TextOverflow.ellipsis);
      expect(result.maxLines, 2);
    });
  });

  group('解析样式', () {
    group('ResolvedStyle', () {
      test('initial 三组都是 initial', () {
        expect(identical(ResolvedStyle.initial.textStyle, ResolvedStyle.initialTextStyle), isTrue);
        expect(identical(ResolvedStyle.initial.inheritedBox, InheritedBox.initial), isTrue);
        expect(identical(ResolvedStyle.initial.box, ResolvedBox.initial), isTrue);
      });

      test('fromParent 子节点 identical 共享父可继承组', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000), fontSize: 16),
          inheritedBox: InheritedBox(direction: TextDirection.ltr),
          box: ResolvedBox(width: Dimension.pixels(100), height: Dimension.pixels(50), bgColor: Color(0xFFFFFFFF)),
        );
        final child = ResolvedStyleBuilder.fromParent(parent).build();

        // 关键不变量：identical 共享父引用
        expect(identical(child.textStyle, parent.textStyle), isTrue, reason: '子节点必须 identical 共享父的 textStyle');
        expect(identical(child.inheritedBox, parent.inheritedBox), isTrue, reason: '子节点必须 identical 共享父的 inheritedBox');
        // box 不继承，子节点 initial
        expect(identical(child.box, ResolvedBox.initial), isTrue);
      });

      test('子节点共享文字和图标样式，但不继承段落局部字段和盒样式', () {
        const parent = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          textDecorationLine: TextDecoration.underline,
          textBackgroundColor: Color(0xFFFFFF00),
          softWrap: false,
          textOverflow: TextOverflow.ellipsis,
          maxLines: 1,
          inheritedBox: InheritedBox(direction: TextDirection.ltr),
          box: ResolvedBox(width: Dimension.pixels(100)),
        );

        final child = ResolvedStyleBuilder.fromParent(parent).build();

        expect(child.textStyle.color, const Color(0xFFFF0000));
        expect(child.textDecorationLine, isNull);
        expect(child.textBackgroundColor, isNull);
        expect(child.softWrap, isNull);
        expect(child.textOverflow, isNull);
        expect(child.maxLines, isNull);
        expect(identical(child.inheritedBox, parent.inheritedBox), isTrue);
        expect(identical(child.box, ResolvedBox.initial), isTrue);
      });

      test('copyWith 只清除显式传 null 的段落与装饰字段', () {
        const local = ResolvedStyle(
          textAlign: TextAlign.center,
          softWrap: false,
          textOverflow: TextOverflow.fade,
          maxLines: 2,
          textDecorationLine: TextDecoration.underline,
          textBackgroundColor: Color(0xff123456),
        );
        final cleared = local.copyWith(
          softWrap: null,
          textOverflow: null,
          maxLines: null,
          textDecorationLine: null,
          textBackgroundColor: null,
        );
        expect(cleared, const ResolvedStyle(textAlign: TextAlign.center));
        expect(cleared.inheritedValuesDiffer(local), isFalse);
        expect(cleared.inheritedValuesDiffer(ResolvedStyle.initial), isTrue);
        expect(cleared.copyWith(textAlign: null), ResolvedStyle.initial);
      });

      test('copyWith 替换单组', () {
        const a = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(),
          box: ResolvedBox(width: Dimension.pixels(100)),
        );
        final b = a.copyWith(box: const ResolvedBox(width: Dimension.pixels(200)));
        expect(b.box.width, const Dimension.pixels(200));
        expect(identical(b.textStyle, a.textStyle), isTrue, reason: '未指定 group 应保持 identical');
        expect(identical(b.inheritedBox, a.inheritedBox), isTrue);
      });

      test('== 全 group 比较', () {
        const a = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(),
          box: ResolvedBox(width: Dimension.pixels(100)),
        );
        const b = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(),
          box: ResolvedBox(width: Dimension.pixels(100)),
        );
        const c = ResolvedStyle(
          textStyle: TextStyle(color: Color(0xFFFF0000)),
          inheritedBox: InheritedBox(),
          box: ResolvedBox(width: Dimension.pixels(200)),
        );
        expect(a, b);
        expect(a.hashCode, b.hashCode);
        expect(a, isNot(c));
      });
    });
  });
}
