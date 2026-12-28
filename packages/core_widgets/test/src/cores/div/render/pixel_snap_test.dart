import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivTestAccess;
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show MatrixUtils, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final box = find.byType(Div);
  final childKey = ValueKey('content');
  final content = find.byKey(childKey);
  final color = Color(0xff123456);
  final position = Offset(10.1, 8.2);

  Widget host(Widget child, {Offset? origin, double? width}) => Directionality(
    textDirection: .ltr,
    child: Stack(
      children: [Positioned(width: width, left: (origin ?? position).dx, top: (origin ?? position).dy, child: child)],
    ),
  );

  Widget buildDiv({bool? snap, Transform? transform, EdgeInsets? margin, Event? event, Semantics? semantics}) => Div(
    style: Style(
      width: 24,
      height: 16,
      margin: margin,
      transform: transform,
      bgColor: color,
      options: snap == null ? null : StyleOptions(pixelSnap: snap),
    ),
    event: event,
    semantics: semantics,
    child: CustomPaint(key: childKey, size: Size.infinite),
  );

  for (final ratio in [1.0, 1.25, 1.75, 2.0]) {
    testWidgets('缩放 $ratio 下对齐物理像素，保持布局尺寸，关闭后还原', (tester) async {
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(host(buildDiv()));
      expect(tester.getTopLeft(content), position);
      final render = tester.renderObject<RenderDiv>(box);
      final layouts = render.debugLayoutCount;
      final size = render.size;
      await tester.pumpWidget(host(buildDiv(snap: true)));
      expect(render.committedResolvedStyle.options?.pixelSnap, isTrue);
      final expected = Offset((position.dx * ratio).round() / ratio, (position.dy * ratio).round() / ratio);
      expect(tester.getTopLeft(content), offsetMoreOrLessEquals(expected));
      expect(render.size, size);
      expect(render.debugLayoutCount, layouts);
      expect(
        box,
        paints..something((method, args) {
          if (method != #drawRect) return false;
          final rect = args.first as Rect;
          return rect.size == size && (rect.topLeft + position - expected).distance < 1e-8;
        }),
      );
      await tester.pumpWidget(host(buildDiv(snap: false)));
      expect(render.committedResolvedStyle.options?.pixelSnap, isFalse);
      expect(tester.getTopLeft(content), position);
      expect(render.debugLayoutCount, layouts);
    });
  }

  testWidgets('仅对齐底色与边框：切换后不平移子内容、语义和相邻槽的命中边界', (tester) async {
    const ratio = 1.25;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.resetDevicePixelRatio);
    const origin = Offset(.25, .25);
    const size = Size(23, 17);
    final taps = <Offset>[];
    for (final border in [false, true]) {
      int? layouts;
      for (final snap in [false, true, false]) {
        await tester.pumpWidget(
          host(
            Div(
              style: .new(
                width: size.width,
                height: size.height,
                bgColor: color,
                border: border ? const .all() : null,
                options: .new(snapDecoration: snap),
              ),
              event: .new(onTap: (e) => taps.add(e.localPosition)),
              semantics: const .new(container: true, label: '行'),
              child: CustomPaint(key: childKey, size: .infinite),
            ),
            origin: origin,
          ),
        );
        final render = tester.renderObject<RenderDiv>(box);
        layouts ??= render.debugLayoutCount;
        expect(render.debugLayoutCount, layouts);
        expect(tester.getRect(content), origin & size);
        expect(tester.getSemantics(box).rect.size, size);
        // 左上角对齐后位于原点，右下角取整到 29×22；命中仍从原来的 .25 开始。
        final extent = snap ? const Size(29 / ratio, 22 / ratio) : size;
        expect(box, paints..rect(rect: (snap ? -origin : Offset.zero) & extent));
        taps.clear();
        await tester.tapAt(const .new(.125, 8));
        await tester.tapAt(const .new(.375, 8));
        expect(taps, [const Offset(.125, 7.75)]);
      }
    }
  });

  testWidgets('装饰单独对齐不拆开裁剪，整盒对齐优先且不会叠加位移', (tester) async {
    tester.view.devicePixelRatio = 1.25;
    addTearDown(tester.view.resetDevicePixelRatio);
    const origin = Offset(.25, .25);
    for (final (snap, clip) in [(false, true), (true, true), (true, false), (false, false)]) {
      await tester.pumpWidget(
        host(
          Div(
            style: .new(
              width: 23,
              height: 17,
              bgColor: color,
              options: .new(snapDecoration: true, pixelSnap: snap),
              clipBehavior: clip ? .hardEdge : null,
            ),
            child: CustomPaint(key: childKey, size: .infinite),
          ),
          origin: origin,
        ),
      );
      expect(tester.getTopLeft(content), snap ? Offset.zero : origin);
      final expected = snap || !clip ? -origin & const Size(23.2, 17.6) : Offset.zero & const Size(23, 17);
      expect(box, paints..rect(rect: expected));
    }
  });

  testWidgets('原点已对齐时仍对齐右边和底边，切换不改变内容尺寸', (tester) async {
    tester.view.devicePixelRatio = 1.25;
    addTearDown(tester.view.resetDevicePixelRatio);
    final taps = <Offset>[];
    final size = Size(23, 17);
    for (final snap in [false, true, false]) {
      await tester.pumpWidget(
        host(
          Div(
            style: Style(
              width: size.width,
              height: size.height,
              bgColor: color,
              options: StyleOptions(pixelSnap: snap),
            ),
            event: Event(onTap: (e) => taps.add(e.localPosition)),
            semantics: Semantics(container: true, label: '盒子'),
            child: CustomPaint(key: childKey, size: Size.infinite),
          ),
          origin: Offset.zero,
        ),
      );
      // 28.75 × 21.25 个物理像素，右边外扩，底边内收。
      final painted = snap ? Size(29 / 1.25, 21 / 1.25) : size;
      expect(box, paints..rect(rect: Offset.zero & painted));
      expect(tester.getSize(content), size);
      expect(tester.getSemantics(box).rect.size, painted);
      taps.clear();
      await tester.tapAt(Offset(23.1, 8));
      await tester.tapAt(Offset(8, 16.9));
      expect(taps, [snap ? Offset(23.1, 8) : Offset(8, 16.9)]);
    }
  });

  testWidgets('祖先跳过绘制时，命中与语义使用最新布局尺寸', (tester) async {
    var taps = 0;
    Widget tree(double opacity, double width) => host(
      FadeTransition(
        opacity: AlwaysStoppedAnimation(opacity),
        alwaysIncludeSemantics: true,
        child: Div(
          style: Style(width: width, height: 16, options: StyleOptions(pixelSnap: true)),
          semantics: Semantics(container: true, label: '盒子'),
          event: Event(onTap: (_) => taps++),
        ),
      ),
    );

    await tester.pumpWidget(tree(1, 20));
    final render = tester.renderObject<RenderDiv>(box);
    expect(tester.getSemantics(box).rect.width, 20);
    await tester.pumpWidget(tree(0, 100));
    expect(tester.renderObject<RenderDiv>(box), same(render));
    expect(render.size.width, 100);
    expect(tester.getSemantics(box).rect.width, 100);
    await tester.tapAt(position + Offset(80, 8));
    expect(taps, 1);
  });

  testWidgets('六等分的中线恰落在半个物理像素时，两侧绘制共用同一条边', (tester) async {
    final ratio = 1.25;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.resetDevicePixelRatio);
    final tile = Expanded(
      child: Div(
        style: Style(height: 16, bgColor: color, options: StyleOptions(pixelSnap: true)),
      ),
    );
    await tester.pumpWidget(host(Row(children: List.filled(6, tile)), width: 196, origin: Offset.zero));

    // 196 / 2 × 1.25 = 122.5，左右两侧都应取整到 123。
    for (final i in [2, 3]) {
      final target = box.at(i);
      final x = tester.getTopLeft(target).dx;
      expect(
        target,
        paints..something((method, args) {
          if (method != #drawRect) return false;
          final rect = args.first as Rect;
          final edge = x + (i == 2 ? rect.right : rect.left);
          return (edge * ratio - 123).abs() < 1e-8;
        }),
      );
    }
  });

  testWidgets('对齐后命中范围、事件坐标和语义边界跟随绘制', (tester) async {
    tester.view.devicePixelRatio = 1.25;
    addTearDown(tester.view.resetDevicePixelRatio);
    final taps = <Offset>[];
    await tester.pumpWidget(
      host(
        buildDiv(
          snap: true,
          event: Event(onTap: (e) => taps.add(e.localPosition)),
          semantics: Semantics(container: true, label: '对齐'),
        ),
      ),
    );
    final origin = Offset(10.4, 8);
    final node = tester.getSemantics(box);
    var bounds = node.rect;
    for (SemanticsNode? n = node; n != null; n = n.traversalParent) {
      if (n.transform case final transform?) bounds = MatrixUtils.transformRect(transform, bounds);
    }
    expect(bounds.topLeft / 1.25, offsetMoreOrLessEquals(origin));
    await tester.tapAt(Offset(10.2, 12));
    expect(taps, isEmpty);
    await tester.tapAt(origin + Offset(23.9, 4));
    expect(taps.single, offsetMoreOrLessEquals(Offset(23.9, 4)));
  });

  testWidgets('计入祖先缩放、外边距与自身平移，位置变化后重新对齐', (tester) async {
    tester.view.devicePixelRatio = 1.75;
    addTearDown(tester.view.resetDevicePixelRatio);
    final target = ScaleTransition(
      scale: AlwaysStoppedAnimation(1.5),
      alignment: Alignment.topLeft,
      child: buildDiv(snap: true, transform: Transform.translate(.25, .5), margin: EdgeInsets.all(1.3)),
    );
    for (final point in [position, Offset(4.8, 12.55)]) {
      await tester.pumpWidget(host(target, origin: point));
      final physical = (point + Offset(1.55, 1.8) * 1.5) * 1.75;
      expect(
        tester.getTopLeft(content) * 1.75,
        offsetMoreOrLessEquals(Offset(physical.dx.roundToDouble(), physical.dy.roundToDouble())),
      );
    }
  });

  testWidgets('旋转时保留原始绘制位置', (tester) async {
    for (final ancestor in [true, false]) {
      Widget rotated(bool snap) => ancestor
          ? RotationTransition(
              turns: AlwaysStoppedAnimation(.05),
              child: buildDiv(snap: snap),
            )
          : buildDiv(snap: snap, transform: Transform.rotate(.3));
      await tester.pumpWidget(host(rotated(false)));
      final original = tester.getTopLeft(content);
      await tester.pumpWidget(host(rotated(true)));
      expect(tester.getTopLeft(content), original);
    }
  });

  testWidgets('单独切换对齐不触发文本重新排版', (tester) async {
    Widget text(bool snap) => Div(
      style: Style(
        options: StyleOptions(pixelSnap: snap),
        textOptions: TextOptions(locale: Locale('zh')),
      ),
      child: '测试',
    );
    await tester.pumpWidget(host(text(false)));
    final render = tester.renderObject<RenderDiv>(box);
    final layouts = render.debugLayoutCount;
    await tester.pumpWidget(host(text(true)));
    expect(render.debugLayoutCount, layouts);
  });
}
