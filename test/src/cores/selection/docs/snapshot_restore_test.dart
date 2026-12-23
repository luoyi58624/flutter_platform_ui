import 'package:base_ui/base_ui.dart' show ElScroll, ElSelectionController, ElDocsSelection, ElView;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/selection/core/core.dart';

import '../support/selection.dart';

Offset _position(SelectionParticipant member, int offset) {
  final caret = member.selectionCaretGeometryAt(offset)!;
  return member.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
}

void main() {
  testWidgets('句柄跨节点后在重排和滚动后恢复原 Unicode 端点', (tester) async {
    const selected = 'A👩🏽‍💻e\u0301';
    const first = '${selected}Z';
    final controller = ElSelectionController();
    final scroll = ScrollController();
    final inset = ValueNotifier(0.0);
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    addTearDown(inset.dispose);
    final changes = <String?>[];

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            height: 180,
            child: ElDocsSelection(
              controller: controller,
              onSelectionChanged: changes.add,
              child: ElScroll(
                controller: scroll,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: inset,
                    builder: (context, top, child) => Padding(
                      padding: EdgeInsets.only(top: top),
                      child: child,
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ElView(child: first),
                        SizedBox(height: 80),
                        ElView(child: 'second document node'),
                        SizedBox(height: 500),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final root = selectionRoots(tester).single;
    final members = root.registry.ordered;
    expect(members, hasLength(2));
    await mouseDrag(
      tester,
      _position(members.first, 0) + const Offset(1, 0),
      _position(members.first, selected.length) - const Offset(1, 0),
    );
    expect(changes.last, selected);

    final backend = root.session.backend;
    final mark = backend.capturePosition(SelectionHandleSide.end)!;
    final anchor = backend.prepareHandle(SelectionHandleSide.end)!;
    expect(backend.moveHandle(anchor, SelectionHandleSide.end, _position(members.last, 5)).changed, isTrue);
    await tester.pump();
    expect(changes.last, startsWith('$first\nsecon'));

    inset.value = 48;
    await tester.pump();
    scroll.jumpTo(24);
    await tester.pump();
    expect(backend.restorePosition(anchor, SelectionHandleSide.end, mark), isTrue);
    await tester.pump();
    expect(changes.last, selected);
    expect(controller.text, selected);
    expect(members.first.currentSelectionRange, TextRange(start: 0, end: selected.length));
  });
}
