import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

/// 真实 ContextMenu 和嵌套浮层。所有坐标均以逻辑像素表示，断言以实际绘制边界为准。
class MenuScene {
  MenuScene(this.tester, this.size, {this.dpr = 1}) {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = size * dpr;
    addTearDown(tester.view.reset);
  }

  final WidgetTester tester;
  final Size size;
  final double dpr;
  final _key = GlobalKey<PopupState>();
  final panels = find.byType(Menu);
  PopupState get popup => _key.currentState!;

  // 不对称安全区和边距：可用范围为 (28, 34) 到 (width - 42, height - 48)。
  static const _safe = EdgeInsets.fromLTRB(16, 24, 28, 32);
  static const _padding = EdgeInsets.fromLTRB(12, 10, 14, 16);

  /// 更新窗口遮挡时保留同一个 Popup 和菜单实例。
  Future<void> mount({
    required TextDirection direction,
    required List<MenuItem> items,
    required MenuStyle style,
    Offset offset = Offset.zero,
  }) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (context, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(padding: _safe),
          child: Directionality(
            textDirection: direction,
            child: Overlay.wrap(
              child: ContextMenu(
                popupKey: _key,
                menus: items,
                style: style,
                offset: offset,
                viewportPadding: _padding,
                triggers: const {},
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(Offset point) async {
    popup.open(position: point);
    await tester.pumpAndSettle();
    expect(panels, findsOneWidget);
    expect(popup.position, point);
    expectRect(panel(0), popup.geometry!.panelRect, '根面板实测范围与浮层报告不一致');
  }

  Future<void> reset() async {
    popup.close(immediate: true);
    await tester.pump();
    expect(panels, findsNothing);
  }

  Finder label(String value) => find.byWidgetPredicate((widget) => widget is Text && widget.data == value);
  Finder row(String value) => find
      .ancestor(
        of: label(value),
        matching: find.byWidgetPredicate((widget) => widget is Div && widget.event?.onTap != null),
      )
      .first;

  Rect panel(int index) => tester.getRect(panels.at(index));
  Rect line(String title) => tester.getRect(row(title));
  PopupGeometry geometry(int index) => Popup.of(tester.element(panels.at(index))).geometry!;

  Future<void> tap(String title, int count) async {
    expect(label(title).hitTestable(), findsOneWidget, reason: '当前层无法命中 $title');
    await tester.tap(label(title));
    await tester.pumpAndSettle();
    expect(panels, findsNWidgets(count), reason: '点击 $title 后的面板层数');
  }

  void expectRect(Rect actual, Rect expected, String reason) {
    expect(actual.topLeft, offsetMoreOrLessEquals(expected.topLeft, epsilon: .01), reason: reason);
    expect(actual.bottomRight, offsetMoreOrLessEquals(expected.bottomRight, epsilon: .01), reason: reason);
  }

  /// 不借助 Popup 的安全区计算，独立核对所有层的物理边缘。
  void expectInside(Rect viewport) {
    for (var i = 0; i < panels.evaluate().length; i++) {
      final rect = panel(i);
      expect(rect.isEmpty, isFalse, reason: '第 ${i + 1} 层没有可见尺寸');
      expectRect(rect.intersect(viewport), rect, '第 ${i + 1} 层 $rect 越过 $viewport');
    }
  }
}
