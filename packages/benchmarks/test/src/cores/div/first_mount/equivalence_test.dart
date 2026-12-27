import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cases.dart';

void main() {
  testWidgets('同一固定字体下比较行盒、基线、命中、语义和实际像素', (tester) async {
    final key = GlobalKey();
    final label = GlobalKey();
    Future<void> mount(Widget batch) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: DefaultTextStyle(
          style: MountCase.textStyle,
          child: MediaQuery.withNoTextScaling(
            child: Align(
              alignment: .topLeft,
              child: SizedBox.square(
                dimension: 320,
                child: RepaintBoundary(
                  key: key,
                  child: Semantics(
                    key: label,
                    container: true,
                    explicitChildNodes: true,
                    child: Align(alignment: .topLeft, child: batch),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Future<Uint8List> pixels() async {
      final layer = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final bytes = await tester.runAsync(() async {
        final image = await layer.toImage();
        try {
          return (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      });
      return bytes!;
    }

    // Flutter 可以把相邻 Text 合并到父节点，Div 文本自身是语义边界。
    // 显式拆行后比较读屏顺序、方向和点击动作，不能只看容器的 label。
    List<(String, TextDirection?, bool)> spokenRows() {
      final result = <(String, TextDirection?, bool)>[];
      bool visit(SemanticsNode node) {
        if (node.label.isNotEmpty) {
          result.add((node.label, node.textDirection, node.getSemanticsData().hasAction(.tap)));
        }
        node.visitChildren(visit);
        return true;
      }

      visit(tester.getSemantics(find.byKey(label)));
      return result;
    }

    for (final (scene, mode) in [
      for (final scene in MountCase.values)
        for (final mode in scene == .list ? ['vary'] : ['shared', 'equal', 'vary']) (scene, mode),
    ]) {
      final list = scene == .list;
      List<(Size, double?, bool)>? rows;
      final semantics = <String, List<(String, TextDirection?, bool)>>{};
      final reference = <String, Uint8List>{};
      for (final arm in ['flutter', 'div']) {
        final official = arm == 'flutter';
        final scroll = list ? ScrollController() : null;
        final batch = scene.batch(arm, mode, list ? 100 : 4, scroll: scroll);
        await mount(batch);
        Future<void> check(String phase) async {
          final rgba = await pixels();
          if (official) {
            reference[phase] = rgba;
            semantics[phase] = spokenRows();
            if (scene.index >= MountCase.text.index) {
              expect(semantics[phase], hasLength(list ? 10 : 4));
              expect(rgba.any((byte) => byte != 0), isTrue);
            }
            if (phase == 'down') expect(listEquals(reference['scroll'], rgba), isFalse);
            if (phase == 'up') expect(listEquals(reference['scroll'], rgba), isTrue);
          } else {
            expect(spokenRows(), semantics[phase], reason: '${scene.name} / $mode / $phase');
            expect(listEquals(reference[phase], rgba), isTrue, reason: '${scene.name} / $mode / $phase');
          }
        }

        if (scroll == null) {
          final current = <(Size, double?, bool)>[];
          tester.element(find.byWidget(batch)).visitChildElements((child) {
            final box = child.findRenderObject()! as RenderBox;
            current.add((
              box.size,
              box.getDryBaseline(box.constraints, .alphabetic),
              box.hitTest(BoxHitTestResult(), position: .new(box.size.width / 4, box.size.height / 2)),
            ));
          });
          expect(current, hasLength(4));
          if (official) {
            rows = current;
          } else {
            expect(current, rows, reason: scene.name);
          }
        }
        await check('mount');
        if (scroll != null) {
          scroll.jumpTo(320);
          await tester.pump();
          await check('scroll');
          final gesture = await tester.startGesture(const .new(20, 16), kind: .mouse);
          await tester.pump();
          await check('down');
          await gesture.up();
          await tester.pump();
          await check('up');
        }
        await tester.pumpWidget(const SizedBox());
        scroll?.dispose();
      }
    }
  });
}
