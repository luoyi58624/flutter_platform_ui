import 'package:base_ui/base_ui.dart' show ElSemantics, ElView;

import 'dart:ui' show SemanticsFlags;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/semantics.dart';
import '../support/reparent.dart';

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);
  testWidgets('焦点切换不能在待布局子树上提前提交语义，下一帧仍正确上报焦点', (tester) async {
    final semantics = tester.ensureSemantics();
    final focus = FocusNode();
    final leaf = GlobalKey();
    final target = GlobalKey();
    try {
      await tester.pumpWidget(
        lifecycleHost(
          ElView(
            semantics: ElSemantics(container: true),
            child: Column(
              children: [
                ElView(key: target, focusNode: focus, child: 'focus target'),
                ElView(
                  key: leaf,
                  semantics: ElSemantics(label: 'layout child'),
                  child: 'pending layout',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final render = tester.renderObject<RenderBox>(find.byKey(leaf));
      render.markNeedsLayout();
      render.markNeedsSemanticsUpdate();
      final batches = binding.batches;
      focus.requestFocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
      expect(tester.takeException(), isNull, reason: 'idle 只表示不在帧内，不表示所有布局已经干净');
      expect(binding.batches, batches, reason: '待布局子树必须等布局完成，不能提前提交旧几何');
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      expect(tester.getSemantics(find.byKey(target)).flagsCollection.isFocused.toBoolOrNull(), isTrue);
      final submitted = binding.expectSubmittedFields(tester, find.byKey(target), {#label: 'focus target'});
      final flags = submitted.fields[#flags] as SemanticsFlags;
      expect(flags.isFocused.toBoolOrNull(), isTrue);
      binding.expectGeometry(tester, find.byKey(leaf));
      await tester.pumpWidget(ElView());
      expect(tester.takeException(), isNull);
    } finally {
      focus.dispose();
      semantics.dispose();
    }
  });
}
