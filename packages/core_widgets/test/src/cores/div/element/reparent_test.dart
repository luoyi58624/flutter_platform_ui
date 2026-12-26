import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/reparent.dart';

void main() {
  testWidgets('View 连续重挂到新级联祖先后颜色、点击和键盘焦点均更新', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final button = GlobalKey();
    final focus = FocusNode();
    var taps = 0;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          wrap: (generation, child) => Div(
            style: Style(color: generation.isEven ? Color(0xff123456) : Color(0xffabcdef)),
            child: child,
          ),
          child: Div(
            key: button,
            focusNode: focus,
            event: Event(
              onTap: (_) => taps++,
              onKeyDown: (event) {
                if (event.logicalKey != LogicalKeyboardKey.enter) return;
                taps++;
                event.preventDefault();
              },
            ),
            semantics: Semantics(container: true, mergeDescendants: true, button: true, onTap: () => taps++),
            child: '搬迁按钮',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final render = tester.renderObject<RenderDiv>(find.byKey(button));
    for (var i = 1; i <= 3; i++) {
      await reparent(tester, move);
      expect(tester.renderObject(find.byKey(button)), same(render));
      expect(render.committedResolvedStyle.textStyle.color, i.isEven ? Color(0xff123456) : Color(0xffabcdef));
      await tester.tap(find.byKey(button));
      await tester.pump();
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, i * 2);
      expect(focus.hasFocus, isTrue);
      expect(tester.getSemantics(find.byKey(button)).label, '搬迁按钮');
    }
    await tester.pumpWidget(Div());
    focus.dispose();
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });
}
