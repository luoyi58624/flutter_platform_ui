import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../support/selection.dart';

Offset _position(SelectionParticipant member, int offset) {
  final caret = member.selectionCaretGeometryAt(offset)!;
  return member.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
}

void main() {
  testWidgets('句柄跨节点后在重排和滚动后恢复原 Unicode 端点', (tester) async {
    const selected = 'A👩🏽‍💻e\u0301';
    const first = '${selected}Z';
    final controller = SelectionController();
    final scroll = ScrollController();
    final inset = ValueNotifier(0.0);
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    addTearDown(inset.dispose);
    final changes = <String?>[];

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Div(
          style: Style(alignment: Alignment.topLeft),
          child: Div(
            style: Style(width: 320, height: 180),
            child: DocsSelection(
              controller: controller,
              onSelectionChanged: changes.add,
              child: Scroll(
                controller: scroll,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: inset,
                    builder: (context, top, child) => Div(
                      style: Style(padding: EdgeInsets.only(top: top)),
                      child: child,
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Div(child: first),
                        Div(style: Style(height: 80)),
                        Div(child: 'second document node'),
                        Div(style: Style(height: 500)),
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
