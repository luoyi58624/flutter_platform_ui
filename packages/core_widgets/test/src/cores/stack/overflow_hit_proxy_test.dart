import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/render/hit_bounds.dart' show OverflowHitTestBoundary;
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        RenderTransform,
        RenderClipPath,
        RenderClipRRect,
        RenderClipRect,
        RenderProxyBox,
        RenderMouseRegion;
import 'package:flutter/widgets.dart' as flutter show Stack;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import 'diagnostics.dart';

Widget _app(Widget child) {
  return Directionality(
    textDirection: .ltr,
    child: TestFrame(alignment: .topLeft, child: child),
  );
}

Widget _target(String tag, List<String> log, {PointerEvents? pointerEvents}) {
  return Div(
    key: ValueKey(tag),
    style: Style(width: 40, height: 40, pointerEvents: pointerEvents),
    event: Event(onTap: (_) => log.add(tag)),
  );
}

Widget _officialOverflowBranch(
  Widget child, {
  Offset offset = const Offset(80, 80),
  HitTestBehavior behavior = .deferToChild,
  void Function()? onPointerDown,
}) {
  return TestBox(
    width: 100,
    height: 100,
    child: Div(
      event: Event(behavior: behavior, onPointerDown: onPointerDown == null ? null : (_) => onPointerDown()),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Row(children: [_Shift(offset, child: child)]),
        ],
      ),
    ),
  );
}

/// 模拟无法通知 Stack 的外部渲染节点，走按需验证的命中分支。
class const _Shift(final Offset offset, {required super.child}) extends SingleChildRenderObjectWidget {
  Matrix4 get matrix => Matrix4.translationValues(offset.dx, offset.dy, 0);
  @override
  RenderTransform createRenderObject(BuildContext context) => RenderTransform(transform: matrix);
  @override
  void updateRenderObject(BuildContext context, RenderTransform renderObject) {
    renderObject.transform = matrix;
  }
}

class const _ForeignClip(final RenderProxyBox Function() create, {required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderProxyBox createRenderObject(BuildContext context) => create();
}

/// 模拟选区反馈层：子项布局仍在，但当前帧不接受任何指针。
class _ClosedGate extends RenderProxyBox implements OverflowHitTestBoundary {
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}

class _RoundClip extends CustomClipper<RRect> {
  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.shortestSide / 2));
  @override
  bool shouldReclip(_RoundClip oldClipper) => false;
}

class _TriangleClipper extends CustomClipper<Path> {
  const _TriangleClipper();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width / 2, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TransformFixture extends StatefulWidget {
  const _TransformFixture({required this.log, super.key});

  final List<String> log;

  @override
  State<_TransformFixture> createState() => _TransformFixtureState();
}

class _TransformFixtureState extends State<_TransformFixture> {
  Offset offset = const Offset(80, 80);

  void updateOffset(Offset value) => setState(() => offset = value);

  @override
  Widget build(BuildContext context) {
    return Stack(children: [_officialOverflowBranch(_target('target', widget.log), offset: offset)]);
  }
}

class _ReorderFixture extends StatefulWidget {
  const _ReorderFixture({required this.log, super.key});

  final List<String> log;

  @override
  State<_ReorderFixture> createState() => _ReorderFixtureState();
}

class _ReorderFixtureState extends State<_ReorderFixture> {
  bool reversed = false;

  void reverseChildren() => setState(() => reversed = !reversed);

  @override
  Widget build(BuildContext context) {
    final tags = reversed ? const <String>['top', 'bottom'] : const <String>['bottom', 'top'];
    return Stack(
      children: <Widget>[
        flutter.Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            for (final tag in tags)
              KeyedSubtree(
                key: ValueKey<String>('branch-$tag'),
                child: _officialOverflowBranch(_target(tag, widget.log)),
              ),
          ],
        ),
      ],
    );
  }
}

void main() {
  testWidgets('穿透式鼠标观察层已经记录的子树，溢出代理不再投递第二次', (tester) async {
    final hits = <String>[];
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            _target('下层', hits),
            _ForeignClip(() => RenderMouseRegion(opaque: false), child: Stack(children: [_target('按钮', hits)])),
          ],
        ),
      ),
    );
    final target = find.byKey(const ValueKey('按钮'));
    final node = tester.renderObject(target);
    final hit = tester.hitTestOnBinding(tester.getCenter(target));
    expect(hit.path.where((entry) => identical(entry.target, node)), hasLength(1));
    final behind = tester.renderObject(find.byKey(const ValueKey('下层')));
    expect(hit.path.where((entry) => identical(entry.target, behind)), hasLength(1));
  });

  testWidgets('外部约束、行列与变换夹层不截断溢出命中路径', (tester) async {
    for (final behavior in HitTestBehavior.values) {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              _officialOverflowBranch(
                _target('target', log),
                behavior: behavior,
                onPointerDown: () => log.add('listener'),
              ),
            ],
          ),
        ),
      );

      await tester.tapAt(const Offset(110, 110));
      expect(log, ['listener', 'target'], reason: '$behavior 下深层 target 与父级指针观察者都必须留在真实 hit path 中');
    }
  });

  testWidgets('translate/scale/rotate 复合后代理命中真实视觉中心', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            _officialOverflowBranch(
              Div(
                style: Style(transform: Transform.rotate(math.pi / 4), transformOrigin: .topLeft),
                child: Div(
                  style: Style(transform: Transform.scale(1.5), transformOrigin: .topLeft),
                  child: _target('transformed', log),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('transformed'))));
    expect(log, ['transformed']);
  });

  testWidgets('Div 直连且无溢出时不注册代理', (tester) async {
    await tester.pumpWidget(
      _app(Stack(children: [Positioned(left: 10, top: 10, child: _target('normal', <String>[]))])),
    );
    final stack = tester.renderObject<RenderBox>(find.byType(Stack));
    expect(stack.debugOverflowHitProxyCount, 0);
  });

  testWidgets('代理不绕过子树命中边界；上层拒绝后由下层接收点击', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            _target('lower', log),
            _ForeignClip(_ClosedGate.new, child: _target('hidden', log)),
          ],
        ),
      ),
    );
    await tester.tapAt(Offset(10, 10));
    expect(log, ['lower']);
  });

  testWidgets('动态 transform 后下一次命中使用新 geometry', (tester) async {
    final key = GlobalKey<_TransformFixtureState>();
    final log = <String>[];
    await tester.pumpWidget(_app(_TransformFixture(key: key, log: log)));
    final stack = tester.renderObject<RenderBox>(find.byType(Stack));
    final geometryVersion = stack.debugOverflowHitGeometryVersion;

    await tester.tapAt(const Offset(110, 110));
    expect(log, ['target']);
    log.clear();

    key.currentState!.updateOffset(const Offset(20, 20));
    await tester.pump();
    expect(stack.debugOverflowHitGeometryVersion, geometryVersion, reason: 'paint 只标记待验证，不得抢跑遍历深层代理');
    await tester.tapAt(const Offset(110, 110));
    expect(log, isEmpty, reason: '旧代理边界必须立即失效');
    expect(stack.debugOverflowHitGeometryVersion, greaterThan(geometryVersion), reason: '下一次真正读取代理前必须刷新官方 transform');
    await tester.tapAt(const Offset(30, 30));
    expect(log, ['target']);
  });

  testWidgets('官方多子节点原地重排后代理命中顺序同步翻转', (tester) async {
    final key = GlobalKey<_ReorderFixtureState>();
    final log = <String>[];
    await tester.pumpWidget(_app(_ReorderFixture(key: key, log: log)));
    final bottomBefore = tester.renderObject(find.byKey(const ValueKey<String>('bottom')));
    final topBefore = tester.renderObject(find.byKey(const ValueKey<String>('top')));
    await tester.tapAt(const Offset(110, 110));
    expect(log, ['top']);
    log.clear();

    key.currentState!.reverseChildren();
    await tester.pump();
    expect(tester.renderObject(find.byKey(const ValueKey<String>('bottom'))), same(bottomBefore));
    expect(tester.renderObject(find.byKey(const ValueKey<String>('top'))), same(topBefore));
    await tester.tapAt(const Offset(110, 110));
    expect(log, ['bottom'], reason: 'route 未变化时也必须检测官方 parent 的 paint-order 变化');
  });

  testWidgets('ClipRect 封口后代理不可命中裁剪外内容', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        TestBox(
          width: 140,
          height: 140,
          child: Stack(
            children: [
              Positioned.fill(child: _target('underlay', log)),
              Positioned(
                left: 0,
                top: 0,
                width: 100,
                height: 100,
                zIndex: 1,
                child: _ForeignClip(RenderClipRect.new, child: _officialOverflowBranch(_target('clipped', log))),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tapAt(const Offset(110, 110));
    expect(log, ['underlay']);
  });

  testWidgets('ClipRRect 与 ClipPath 的精确形状不会被代理绕过', (tester) async {
    Future<void> verify(Widget Function(Widget child) clip) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          TestBox(
            width: 100,
            height: 100,
            child: Stack(
              children: [
                Positioned.fill(child: _target('underlay', log)),
                Positioned.fill(
                  zIndex: 1,
                  child: clip(
                    TestBox(
                      width: 100,
                      height: 100,
                      child: Div(
                        style: const Style(width: 100, height: 100),
                        event: Event(onTap: (_) => log.add('clipped')),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(2, 2));
      expect(log, ['underlay']);
    }

    await verify((child) => _ForeignClip(() => RenderClipRRect(clipper: _RoundClip()), child: child));
    await verify((child) => _ForeignClip(() => RenderClipPath(clipper: const _TriangleClipper()), child: child));
  });

  testWidgets('高 zIndex 的溢出代理优先于低层正常 child', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        TestBox(
          width: 140,
          height: 140,
          child: Stack(
            children: [
              Positioned.fill(child: _target('underlay', log)),
              Positioned(left: 0, top: 0, zIndex: 5, child: _officialOverflowBranch(_target('top', log))),
            ],
          ),
        ),
      ),
    );

    await tester.tapAt(const Offset(110, 110));
    expect(log, ['top']);
  });

  testWidgets('pointerEvents none 的溢出代理穿透到低层', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        TestBox(
          width: 140,
          height: 140,
          child: Stack(
            children: [
              Positioned.fill(child: _target('underlay', log)),
              Positioned(
                left: 0,
                top: 0,
                zIndex: 5,
                child: _officialOverflowBranch(_target('ghost', log, pointerEvents: .none)),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tapAt(const Offset(110, 110));
    expect(log, ['underlay']);
  });

  testWidgets('不可逆 transform 不崩溃也不误命中', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        TestBox(
          width: 140,
          height: 140,
          child: Stack(
            children: [
              Positioned.fill(child: _target('underlay', log)),
              Positioned(
                left: 0,
                top: 0,
                zIndex: 5,
                child: _officialOverflowBranch(
                  Div(
                    style: Style(transform: Transform.scale(0)),
                    child: _target('collapsed', log),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tapAt(const Offset(110, 110));
    expect(log, ['underlay']);
    expect(tester.takeException(), isNull);
  });
}
