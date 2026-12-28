import 'package:core_widgets/cores.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show BenchmarkProbe;
import 'fixture.dart';

void main() {
  for (final scene in ['list', 'table']) {
    testWidgets('$scene：静止指针连续滚动 32 格只激活落点行', (tester) async {
      final run = WheelCase(scene, tester.view.viewId);
      addTearDown(run.dispose);
      await tester.pumpWidget(run.tree());
      var activations = 0;
      DivElement? last;
      BenchmarkProbe.onCascade = (node, stage, _) {
        if (stage != 'resolve' || node is! DivElement || !node.hovered) return;
        if (node.widget.style?.onHover?.bgColor != WheelCase.hover.bgColor) return;
        activations++;
        last = node;
      };
      addTearDown(() => BenchmarkProbe.onCascade = null);
      await tester.sendEventToBinding(run.add);
      await tester.pump();
      expect(activations, 1);
      activations = 0;
      for (var i = 0; i < WheelCase.frames; i++) {
        if (i % WheelCase.spacing == 0 && i < WheelCase.pulses * WheelCase.spacing) {
          await tester.sendEventToBinding(run.wheel(i));
        }
        await tester.pump(i == 0 ? .zero : WheelCase.step);
      }
      expect(run.position.pixels, WheelCase.target);
      final during = activations;
      await tester.pump(const .new(milliseconds: 150));
      await tester.pump();
      debugPrintSynchronously('$scene: ${WheelCase.frames} 帧，滚动中激活 $during 次，含落点 $activations 次');
      expect(last!.hovered, isTrue);
      final box = last!.renderObject;
      expect(box.size.contains(box.globalToLocal(WheelCase.point)), isTrue);
      await tester.sendEventToBinding(run.remove);
      expect(last!.hovered, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(during, 0);
      expect(activations, 1);
    }, variant: TargetPlatformVariant.only(.windows));
  }
}
