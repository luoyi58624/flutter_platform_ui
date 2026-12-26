import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../support/el_test_app.dart';

Widget _app(Widget child) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: Style(alignment: Alignment.topLeft),
        child: child,
      ),
    ),
  );
}

RenderSelectionView _selectionRender(WidgetTester tester) {
  return tester.allRenderObjects.whereType<RenderSelectionView>().first;
}

void main() {
  testWidgets('端点 handle 各用各 participant 色（不透明版），未声明端用 root 色', (tester) async {
    await tester.pumpWidget(
      _app(
        const DocsSelection(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Div(
                child: 'first segment',
                style: Style(onSelection: Style(bgColor: Color(0x55123456))),
              ),
              Div(child: 'second segment'),
            ],
          ),
        ),
      ),
    );
    // 经 render 层控制器通道全选（selectAll 是 imperative 入口，无需手势）。
    final render = _selectionRender(tester);
    render.selectAllSelection();
    await tester.pump();

    final info = render.session.endpointsListenable.value;
    expect(info, isNotNull);
    expect(info!.start.handleColor, const Color(0xFF123456), reason: 'start 端 = 声明节点色的不透明版');
    // 未声明端 = root 平台默认色的不透明版（与声明端不同即证明端点独立取色）。
    expect(info.end.handleColor, isNotNull);
    expect(info.end.handleColor, isNot(const Color(0xFF123456)));
  });
}
