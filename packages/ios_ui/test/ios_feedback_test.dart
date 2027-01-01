import 'package:core_widgets/cores.dart' show Div, Progress, ProgressShape, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String s) => find.byWidgetPredicate((w) => w is Div && w.child == s);
  Widget host(Widget child, {bool accessible = false, bool reduced = false}) {
    Components.instance = const IosComponents(version: .ios26);
    return App(
      child: IosApp(
        builder: (context, nav) => MediaQuery(
          data: MediaQuery.of(context).copyWith(accessibleNavigation: accessible, disableAnimations: reduced),
          child: nav!,
        ),
        home: Center(child: child),
      ),
    );
  }

  testWidgets('条形读数、缓冲和 RTL 与实际进度一致，环形中央保留可点击的操作', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      host(
        Directionality(
          textDirection: .rtl,
          child: Column(
            mainAxisSize: .min,
            children: [
              const Div(
                semantics: .new(mergeDescendants: true, label: 'Downloading'),
                child: Progress(value: 15, max: 12, buffer: 16),
              ),
              Progress.circle(
                max: 1,
                value: .5,
                contentBuilder: (_, _) => Button(onTap: (_) => tapped = true, child: 'II'),
                style: .new(width: 82, height: 82),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final progress = tester.widgetList<Progress>(find.byType(Progress)).toList();
    expect(progress.first.max, 12);
    expect(progress.first.reverse, isNull);
    expect(progress.first.buffer, 16);
    expect(progress.last.shape, ProgressShape.circle);
    final semantics = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == 'Downloading');
    final data = tester.getSemantics(semantics).getSemanticsData();
    expect(data.label, 'Downloading');
    expect(data.value, '100%');
    await tester.tap(label('II'));
    expect(tapped, isTrue);
  });

  testWidgets('未知进度遵守减少动态效果，不持续请求帧', (tester) async {
    await tester.pumpWidget(host(const Column(children: [Progress(), Progress.circle()]), reduced: true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('搜索空状态有可滚动操作，图标标签保留读屏名称', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        SizedBox(
          height: 130,
          width: 210,
          child: IosContentUnavailableView.search(
            query: 'Lisbon',
            actions: [
              Button(
                onTap: (_) => calls++,
                child: const IosLabel(
                  title: 'Retry',
                  style: .iconOnly,
                  icon: Div(child: 'R'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(label('找不到与“Lisbon”匹配的内容。'), findsOneWidget);
    await tester.drag(find.byType(Scroll).first, const .new(0, -220));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == 'Retry'), findsOneWidget);
    await tester.tapAt(tester.getCenter(label('R')));
    expect(calls, 1);
  });

  testWidgets('顶部通知不阻断页面，辅助导航下保留操作，连点撤销只触发一次', (tester) async {
    var count = 0;
    await tester.pumpWidget(host(Button(onTap: (_) => count++, child: 'Page'), accessible: true));
    await tester.pumpAndSettle();
    final notice = IosBanner.show(
      tester.element(label('Page')),
      title: 'Moved',
      message: 'Saved in Archive',
      actionLabel: 'Undo',
      onAction: () => count += 10,
    );
    await tester.pumpAndSettle();
    await tester.pump(const .new(seconds: 8));
    await tester.tap(label('Page'));
    expect(count, 1);
    final point = tester.getCenter(label('Undo'));
    await tester.tapAt(point);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(count, 11);
    expect(notice.isClosed, isTrue);
    await notice.closed;
  });

  testWidgets('对同组通知先替换，再向上拖动取消或关闭，超时不触发动作', (tester) async {
    await tester.pumpWidget(host(const Div(child: 'Page')));
    await tester.pumpAndSettle();
    final source = tester.element(label('Page'));
    final first = IosBanner.show(source, title: 'First', duration: .zero);
    await tester.pumpAndSettle();
    final next = IosBanner.show(source, title: 'Second', duration: .zero);
    await tester.pumpAndSettle();
    expect(first.isClosed, isTrue);
    final origin = tester.getCenter(label('Second'));
    await tester.dragFrom(origin, const .new(0, -70), kind: .mouse);
    await tester.pumpAndSettle();
    expect(next.isClosed, isFalse);
    expect(tester.getCenter(label('Second')), origin);
    final finger = await tester.startGesture(origin);
    await finger.moveBy(const .new(0, -32));
    await tester.pump();
    expect(tester.getCenter(label('Second')).dy, lessThan(origin.dy));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(label('Second')), origin);
    await tester.drag(label('Second'), const .new(0, -70));
    await tester.pumpAndSettle();
    expect(next.isClosed, isTrue);
    final timed = IosBanner.show(source, title: 'Last', actionLabel: 'Send', onAction: () => fail('误触命令'));
    await tester.pumpAndSettle();
    await tester.pump(const .new(seconds: 5));
    await tester.pumpAndSettle();
    expect(timed.isClosed, isTrue);
  });

  testWidgets('底部提示避让键盘，同组替换、重复关闭以及零动画退出', (tester) async {
    await tester.pumpWidget(host(const Div(child: 'Page'), reduced: true));
    await tester.pumpAndSettle();
    final source = tester.element(label('Page'));
    final toast = IosToast.show(source, message: 'One');
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.byType(IosToast)).dy, 588);
    tester.view.viewInsets = .new(bottom: 200 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.byType(IosToast)).dy, 388);
    final last = IosToast.show(source, message: 'Two', duration: .zero);
    await tester.pumpAndSettle();
    expect(toast.isClosed, isTrue);
    expect(label('Two'), findsOneWidget);
    last.close();
    last.close();
    await tester.pumpAndSettle();
    expect(last.isClosed, isTrue);
  });
}
