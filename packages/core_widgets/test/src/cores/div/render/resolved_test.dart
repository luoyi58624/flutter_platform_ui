import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivBinding, RenderDivTestAccess;
import 'package:core_widgets/cores.dart' show DivElement, EventEngin, RenderDiv;
import 'package:core_widgets/style.dart' show Dimension, ResolvedStyle;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'frame.dart' as frame;
import 'intrinsics_cache.dart' as intrinsics_cache;
import 'layout_reference.dart' as layout_reference;
import 'resolved_boundary.dart' as resolved_boundary;

/// 宿主只管理物理父子关系。节点可离树、换父，最终由创建者销毁。
class _Slot extends LeafRenderObjectWidget {
  const _Slot(this.box);

  final RenderDiv box;

  @override
  RenderProxyBox createRenderObject(BuildContext context) => .new(box);

  @override
  void didUnmountRenderObject(RenderProxyBox renderObject) {
    renderObject.child = null;
  }
}

/// 把计数放在容器外，能区分当前盒的局部访问和真正向上穿透的查找。
class _AncestorProbe extends RenderProxyBox {
  _AncestorProbe(super.child);

  int reads = 0;

  @override
  RenderObject? get parent {
    reads++;
    return super.parent;
  }
}

class _Clip extends CustomClipper<Path> {
  final changes = ChangeNotifier();
  double right = 20;
  final _active = <VoidCallback>{};
  int get listeners => _active.length;

  @override
  void addListener(VoidCallback listener) {
    expect(_active.add(listener), isTrue);
    changes.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    expect(_active.remove(listener), isTrue);
    changes.removeListener(listener);
  }

  @override
  Path getClip(Size size) => Path()..addRect(.fromLTWH(0, 0, right, size.height));

  @override
  bool shouldReclip(_Clip oldClipper) => true;
}

void main() {
  group('frame', frame.main);
  group('intrinsics_cache', intrinsics_cache.main);
  group('layout_reference', layout_reference.main);
  group('resolved_boundary', resolved_boundary.main);

  const red = Color(0xffff0000);
  const blue = Color(0xff0000ff);
  const initial = ResolvedStyle(
    box: .new(width: .pixels(48), height: .pixels(8), bgColor: red),
  );

  test('普通叶子与完整 dry 路径一致：无界、紧约束、非零下限和小数', () {
    for (final limits in const <BoxConstraints>[
      .new(),
      .new(minWidth: 10, maxWidth: 70, minHeight: 8, maxHeight: 44),
      .tightFor(width: 60),
      .tightFor(height: 50),
      .tightFor(width: 100, height: 12),
    ]) {
      for (final w in const <Dimension?>[null, .pixels(0), .pixels(12.25), .pixels(200)]) {
        for (final h in const <Dimension?>[null, .pixels(0), .pixels(28.5), .pixels(300)]) {
          final box = RenderDiv.resolved(
            .new(
              box: .new(width: w, height: h, bgColor: blue, alignment: .center),
            ),
          );
          final measured = box.getDryLayout(limits);
          box.layout(limits);
          expect(box.size, measured);
          expect(box.boxSize, limits.constrain(Size(w?.pxPart ?? 0, h?.pxPart ?? 0)));
          expect(box.boxOrigin, Offset.zero);
          expect(box.contentOrigin, Offset.zero);
          box.dispose();
        }
      }
    }
  });

  testWidgets('无盒距文字叶子的实际尺寸与完整 dry 路径一致，切换内边距后恢复', (tester) async {
    final box = RenderDiv.resolved(
      const .new(box: .new(alignment: .bottomRight)),
      child: 'Ag',
    );
    addTearDown(box.dispose);
    for (final limits in const <BoxConstraints>[
      .new(),
      .new(minWidth: 60, minHeight: 34, maxWidth: 90),
      .tightFor(width: 120),
      .tightFor(width: 90, height: 48),
    ]) {
      final expected = box.getDryLayout(limits);
      box.layout(limits);
      expect(box.size, expected);
      expect(box.boxSize, expected);
    }
    const bounds = BoxConstraints(maxWidth: 160);
    box.applyStyle(const .new(box: .new(padding: .all(8))));
    box.layout(bounds);
    expect(box.contentOrigin, const Offset(8, 8));
    box.applyStyle(.initial);
    box.layout(bounds);
    expect(box.size, box.getDryLayout(bounds));
    expect(box.contentOrigin, Offset.zero);
  });

  test('挂载 100 个独立盒子不增加外层父链访问，换父后保留自己的快照', () {
    final column = RenderFlex(direction: .vertical);
    final proxy = _AncestorProbe(column);
    final owner = PipelineOwner();
    final rows = List.generate(100, (_) => RenderDiv.resolved(initial));
    // 空列提供框架自身的访问次数，插入后再计数，排除 adoptChild 的防环检查。
    proxy.reads = 0;
    owner.rootNode = proxy;
    final emptyReads = proxy.reads;
    owner.rootNode = null;
    column.addAll(rows);
    proxy.reads = 0;
    owner.rootNode = proxy;
    expect(proxy.reads, emptyReads);
    owner.rootNode = null;
    final outer = RenderDiv.resolved(const .new(textStyle: .new(color: red)))..add(proxy);
    owner.rootNode = outer;
    for (final row in rows) {
      expect(row.committedResolvedStyle, same(initial));
    }
    owner.rootNode = null;
    outer.remove(proxy);
    proxy.child = null;
    column.removeAll();
    for (final row in rows) {
      row.dispose();
    }
    outer.dispose();
    proxy.dispose();
    column.dispose();
    owner.dispose();
  });

  testWidgets('换父后位移只改变盒内子项命中，不触发布局或扩大父级范围', (tester) async {
    final child = RenderDiv.resolved(initial);
    await tester.pumpWidget(Center(child: _Slot(child)));
    await tester.pumpWidget(const SizedBox());
    final parent = RenderDiv.resolved(initial)..add(child);
    await tester.pumpWidget(Center(child: _Slot(parent)));
    bool hitsChild(double x) {
      final result = BoxHitTestResult();
      parent.hitTest(result, position: .new(x, 4));
      return result.path.any((entry) => identical(entry.target, child));
    }

    expect(hitsChild(4), isTrue);
    final layouts = parent.debugLayoutCount;
    child.applyStyle(
      const .new(
        box: .new(width: .pixels(48), height: .pixels(8), bgColor: red, transform: .translateX(12)),
      ),
    );
    await tester.pump();
    expect(parent.debugLayoutCount, layouts);
    expect(hitsChild(4), isFalse);
    expect(hitsChild(16), isTrue);
    expect(hitsChild(55), isFalse);
    await tester.pumpWidget(const SizedBox());
    parent.remove(child);
    parent.dispose();
    child.dispose();
  });

  testWidgets('复杂盒退回定尺寸后清空旧坐标，重新插入子树使用新的参照', (tester) async {
    final box = RenderDiv.resolved(
      const .new(
        box: .new(width: .pixels(100), height: .pixels(60), padding: .all(3), margin: .all(5)),
      ),
    );
    await tester.pumpWidget(Center(child: _Slot(box)));
    expect(box.boxOrigin, const Offset(5, 5));
    expect(box.contentOrigin, const Offset(8, 8));
    box.applyStyle(initial);
    await tester.pump();
    expect(box.size, const Size(48, 8));
    expect(box.boxOrigin, Offset.zero);
    expect(box.contentOrigin, Offset.zero);

    final child = RenderDiv.resolved(
      const .new(
        box: .new(width: .percent(50), height: .percent(50)),
      ),
    );
    box.add(child);
    await tester.pump();
    expect(child.size, const Size(24, 4));
    box.remove(child);
    await tester.pump();
    expect(box.size, const Size(48, 8));
    await tester.pumpWidget(const SizedBox());
    child.dispose();
    box.dispose();
  });

  testWidgets('普通 RenderProxyBox：初值 → 定尺寸 → 等值 → 换色 → 调整 → 清除', (tester) async {
    final box = RenderDiv.resolved(.initial);
    expect(box.committedResolvedStyle, same(ResolvedStyle.initial));
    await tester.pumpWidget(Center(child: _Slot(box)));
    expect(box.size, Size.zero);
    box.applyStyle(initial);
    await tester.pump();
    expect(box.size, const Size(48, 8));
    expect(box, paints..rect(color: red, rect: const .fromLTWH(0, 0, 48, 8)));
    final layouts = box.debugLayoutCount;

    final equal = ResolvedStyle(
      box: .new(width: .pixels(48), height: .pixels(8), bgColor: red),
    );
    expect(equal, isNot(same(initial)));
    box.applyStyle(equal);
    expect(box.debugNeedsLayout, isFalse);
    expect(box.debugNeedsPaint, isFalse);
    box.applyStyle(
      const .new(
        box: .new(width: .pixels(48), height: .pixels(8), bgColor: blue),
      ),
    );
    expect(box.debugNeedsLayout, isFalse);
    expect(box.debugNeedsPaint, isTrue);
    await tester.pump();
    expect(box.debugLayoutCount, layouts);
    expect(box, paints..rect(color: blue));

    box.applyStyle(
      const .new(
        box: .new(width: .percent(50), height: .pixels(8)),
      ),
    );
    expect(box.debugNeedsLayout, isTrue);
    await tester.pump();
    expect(box.size.width, tester.getSize(find.byType(Center)).width / 2);
    box.applyStyle(.initial);
    await tester.pump();
    expect(box.size, Size.zero);
    expect(box.debugLayoutCount, layouts + 2);
    await tester.pumpWidget(const SizedBox());
    box.dispose();
  });

  testWidgets('直画底色 → 圆角 → 直角 → 无色，使用真实内容盒坐标且不重排', (tester) async {
    ResolvedStyle frame(Color? background, {bool round = false}) => .new(
      box: .new(
        width: const .pixels(48),
        height: const .pixels(8),
        margin: const .fromLTRB(3, 5, 1, 2),
        bgColor: background,
        borderRadius: round ? const .all(.circular(3)) : null,
      ),
    );
    const area = Rect.fromLTWH(3, 5, 48, 8);
    final box = RenderDiv.resolved(frame(red));
    await tester.pumpWidget(Center(child: _Slot(box)));
    final before = box.debugLayoutCount;
    expect(box, paints..rect(color: red, rect: area));
    box.applyStyle(frame(blue, round: true));
    await tester.pump();
    expect(box, paints..rrect(color: blue, rrect: .fromRectAndRadius(area, const .circular(3))));
    box.applyStyle(frame(blue));
    await tester.pump();
    expect(box, paints..rect(color: blue, rect: area));
    box.applyStyle(frame(null));
    await tester.pump();
    expect(box, paintsNothing);
    expect(box.debugLayoutCount, before);
    await tester.pumpWidget(const SizedBox());
    box.dispose();
  });

  testWidgets('所属视图的 DPR 用于物理边框与像素对齐，清除配置不改变布局', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    const value = ResolvedStyle(
      box: .new(
        width: .pixels(23.2),
        height: .pixels(17.2),
        border: .all(borderWidth: 2),
        borderRadius: .all(.circular(4)),
      ),
    );
    final box = RenderDiv.resolved(value);
    await tester.pumpWidget(Align(alignment: .topLeft, child: _Slot(box)));
    final layouts = box.debugLayoutCount;
    expect(box, paints..rrect(strokeWidth: 2));
    box.applyStyle(
      .new(
        box: value.box,
        local: ResolvedStyle.localValues(options: const .new(pixelSnap: true, physicalPixels: true)),
      ),
    );
    expect(box.debugNeedsPaint, isTrue);
    expect(box.debugNeedsLayout, isFalse);
    await tester.pump();
    expect(box, paints..rrect(strokeWidth: 1));
    expect(box.selfHitRect.size, const Size(23, 17));
    box.applyStyle(value);
    await tester.pump();
    expect(box, paints..rrect(strokeWidth: 2));
    expect(box.selfHitRect.size, const Size(23.2, 17.2));
    expect(box.debugLayoutCount, layouts);
    await tester.pumpWidget(const SizedBox());
    box.dispose();
  });

  testWidgets('纯文本使用本地缩放、方向与语义，清空再换载荷', (tester) async {
    final box = RenderDiv.resolved(.initial, child: 'text');
    await tester.pumpWidget(Center(child: _Slot(box)));
    final original = box.size;
    box.applyStyle(
      .new(
        local: ResolvedStyle.localValues(textOptions: const .new(textScaler: .linear(2))),
      ),
    );
    await tester.pump();
    expect(box.size.width, closeTo(original.width * 2, 1));
    box.applyStyle(const .new(inheritedBox: .new(direction: .rtl)));
    await tester.pump();
    expect(box.size, original);
    final config = SemanticsConfiguration();
    box.describeSemanticsConfiguration(config);
    expect(config.textDirection, TextDirection.rtl);
    expect(config.label, 'text');

    box.updateContent(null);
    await tester.pump();
    expect(box.size, Size.zero);
    box.updateContent(const ['a', TextSpan(text: 'b')]);
    await tester.pump();
    expect(box.size.width, greaterThan(0));
    box.semantics = const .new(label: '替代', textDirection: .ltr);
    final updated = SemanticsConfiguration();
    box.describeSemanticsConfiguration(updated);
    expect(updated.label, '替代');
    expect(updated.textDirection, TextDirection.ltr);
    await tester.pumpWidget(const SizedBox());
    box.dispose();
  });

  testWidgets('首次滤镜、纯绘制变换与裁剪、光标和指针穿透独立失效', (tester) async {
    final clip = _Clip();
    final clipped = ResolvedStyle(
      inheritedBox: const .new(),
      box: .new(
        width: const .pixels(48),
        height: const .pixels(8),
        bgColor: red,
        clipPath: clip,
        filter: const .new(blur: 1),
      ),
    );
    final box = RenderDiv.resolved(clipped);
    bool hits(double x) => box.hitTest(BoxHitTestResult(), position: .new(x, 4));
    expect(clip.listeners, 0);
    const key = ValueKey('gate');
    Widget shell({required bool ignoring}) => Center(
      child: IgnorePointer(key: key, ignoring: ignoring, child: _Slot(box)),
    );
    await tester.pumpWidget(shell(ignoring: false));
    final gate = tester.renderObject<RenderIgnorePointer>(find.byKey(key));
    expect(clip.listeners, 1);
    expect(box.needsCompositing, isTrue);
    expect(hits(24), isFalse);
    final layouts = box.debugLayoutCount;
    clip.right = 32;
    clip.changes.notifyListeners();
    expect(box.debugNeedsPaint, isTrue);
    expect(hits(24), isTrue);
    await tester.pump();
    box.applyStyle(
      const .new(
        inheritedBox: .new(cursor: SystemMouseCursors.click),
        box: .new(width: .pixels(48), height: .pixels(8), bgColor: red, transform: .translateX(10)),
      ),
    );
    expect(clip.listeners, 0);
    await tester.pump();
    expect(box.needsCompositing, isFalse);
    expect(box.cursor, SystemMouseCursors.click);
    expect(box.validForMouseTracker, isTrue);
    expect(hits(8), isFalse);
    expect(hits(52), isTrue);
    // 与上一次提交保持相同的图标尺寸，避免引入无关的布局变化。
    box.applyStyle(.new(box: initial.box, inheritedBox: const .new()));
    await tester.pumpWidget(shell(ignoring: true));
    expect(box.validForMouseTracker, isFalse);
    expect(hits(15), isTrue, reason: '穿透由外层控制，不修改独立渲染盒的命中规则');
    expect(gate.hitTest(BoxHitTestResult(), position: const .new(15, 4)), isFalse);
    await tester.pumpWidget(shell(ignoring: false));
    expect(gate.hitTest(BoxHitTestResult(), position: const .new(15, 4)), isTrue);
    expect(box.debugLayoutCount, layouts);
    box.applyStyle(
      const .new(
        box: .new(width: .pixels(48), height: .pixels(8), bgColor: red, opacity: .5),
      ),
    );
    await tester.pump();
    expect(box.isRepaintBoundary, isTrue);
    expect(box.needsCompositing, isTrue);
    box.applyStyle(initial);
    await tester.pump();
    expect(box.isRepaintBoundary, isFalse);
    expect(hits(15), isTrue);
    await tester.pumpWidget(const SizedBox());
    box.dispose();
    clip.changes.dispose();
  });

  testWidgets('离树只采用最新输入，换父和重挂不重复监听，销毁后拒绝写入', (tester) async {
    final clip = _Clip();
    final box = RenderDiv.resolved(initial);
    final clipped = ResolvedStyle(
      box: .new(width: const .percent(50), height: const .pixels(8), clipPath: clip),
    );
    for (var i = 0; i < 20; i++) {
      box.applyStyle(.initial);
      box.applyStyle(clipped);
      expect(box.committedResolvedStyle, same(clipped));
      expect(clip.listeners, 0);
      final width = i.isEven ? 100.0 : 200.0;
      await tester.pumpWidget(
        Center(
          child: SizedBox(
            width: width,
            child: Align(child: _Slot(box)),
          ),
        ),
      );
      expect(box.size.width, width / 2);
      expect(clip.listeners, 1);
      await tester.pumpWidget(const SizedBox());
      expect(clip.listeners, 0);
      expect(box.parent, isNull);
      expect(box.attached, isFalse);
    }
    box.dispose();
    expect(() => box.applyStyle(initial), throwsStateError);
    expect(() => box.committedResolvedStyle, throwsStateError);
    expect(() => box.attach(PipelineOwner()), throwsStateError);
    expect(() => box.updateContent('late'), throwsStateError);
    expect(clip.listeners, 0);
    clip.changes.dispose();
  });

  test('手工盒子没有节点或事件；非法载荷不能替换旧内容', () {
    final box = RenderDiv.resolved(initial, child: 'old');
    final child = RenderProxyBox();
    expect(DivElement.from(box), isNull);
    expect(EventEngin.of(box), isNull);
    expect(() => box.updateContent(child), throwsFlutterError);
    expect(() => box.updateContent(const SizedBox()), throwsFlutterError);
    expect(() => box.updateContent(const ['a', SizedBox()]), throwsFlutterError);
    expect(() => box.updateContent(const TextSpan(children: [WidgetSpan(child: SizedBox())])), throwsFlutterError);
    expect(() => box.semantics = const .new(blockPreviousSemantics: true), throwsFlutterError);
    expect(box.content?.payload, 'old');
    expect(box.committedResolvedStyle, same(initial));
    expect(() => box.add(child), throwsStateError);
    box.updateContent(null);
    box.add(child);
    expect(() => box.updateContent('new'), throwsStateError);
    box.remove(child);
    box.dispose();
    expect(() => box.add(child), throwsStateError);
    child.dispose();
  });
}
