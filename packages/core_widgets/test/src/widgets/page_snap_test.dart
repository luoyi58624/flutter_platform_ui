import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final view = find.byType(Scroll);

  Widget frame(
    PageDriver pages,
    double width, {
    double? second,
    bool padEnds = true,
    bool snap = true,
    ValueChanged<int>? changed,
  }) => EventEngin.root(
    child: Directionality(
      textDirection: .ltr,
      child: Center(
        child: Column(
          mainAxisSize: .min,
          children: [
            for (final w in [width, ?second])
              SizedBox(
                width: w,
                height: second == null ? 500 : 200,
                child: PageView.builder(
                  controller: pages,
                  padEnds: padEnds,
                  pageSnapping: snap,
                  onPageChanged: changed,
                  itemCount: 5,
                  itemBuilder: (_, _) => const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  testWidgets('分页比例 .8 换宽只按页长校正，首尾居中留白不重复补偿', (tester) async {
    final pages = PageDriver(initialPage: 1, viewportFraction: .8);
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300));
    final scroll = tester.state<ScrollState>(view);
    expect((pages.page, scroll.offset, scroll.maxScrollExtent), (1, 240, 960));
    await tester.pumpWidget(frame(pages, 600));
    expect((pages.page, scroll.offset, scroll.maxScrollExtent), (1, 480, 1920));
  });

  for (final (before, after) in [(false, true), (false, false), (true, false)]) {
    testWidgets('尾页吸附交接时按新范围裁剪原目标 padEnds=$before → $after', (tester) async {
      final pages = PageDriver(viewportFraction: .8);
      addTearDown(pages.dispose);
      await tester.pumpWidget(frame(pages, 300, padEnds: before));
      final scroll = tester.state<ScrollState>(view);
      final animation = pages.animateToPage(4, duration: const .new(milliseconds: 500), curve: Curves.linear);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 500));
      await animation;
      expect((scroll.offset, pages.page, pages.isScrolling), (before ? 960 : 900, before ? 4 : 3.75, true));
      await tester.pumpWidget(frame(pages, 600, padEnds: after));
      await tester.pumpAndSettle();
      expect(scroll.maxScrollExtent, after ? 1920 : 1800);
      expect((scroll.offset, pages.page, pages.isScrolling), (scroll.maxScrollExtent, after ? 4 : 3.75, false));
    });
  }

  for (final (fraction, resize, snap, expected) in [
    (.6, false, true, 600.0),
    (.6, true, true, 1440.0),
    (.5, true, true, 1200.0),
    (.8, true, false, 1920.0),
  ]) {
    testWidgets('窄页指令保留原末页：比例 $fraction，换宽 $resize，吸附 $snap', (tester) async {
      final pages = PageDriver(viewportFraction: fraction);
      addTearDown(pages.dispose);
      await tester.pumpWidget(frame(pages, 300, padEnds: false, snap: snap));
      final scroll = tester.state<ScrollState>(view);
      final animation = pages.animateToPage(4, duration: const .new(milliseconds: 500), curve: Curves.linear);
      await tester.pump();
      await tester.pump(Duration(milliseconds: snap ? 500 : 200));
      if (snap) await animation;
      if (resize) await tester.pumpWidget(frame(pages, 600, snap: snap));
      await tester.pumpAndSettle();
      await animation;
      expect(scroll.offset, expected);
      expect(scroll.offset, scroll.maxScrollExtent);
      expect(pages.isScrolling, isFalse);
    });
  }

  testWidgets('父级同宽重建不放大已裁剪的轨迹；只改 padEnds 也可恢复原末页', (tester) async {
    final pages = PageDriver(viewportFraction: .6);
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300, padEnds: false, snap: false));
    final scroll = tester.state<ScrollState>(view);
    final task = pages.animateToPage(4, duration: const .new(milliseconds: 500), curve: Curves.linear);
    await tester.pump();
    await tester.pumpWidget(frame(pages, 300, padEnds: false, snap: false));
    await tester.pump(const .new(milliseconds: 250));
    expect(scroll.offset, 300);
    await tester.pumpWidget(frame(pages, 300, snap: false));
    await tester.pumpAndSettle();
    await task;
    expect(scroll.offset, 720);
  });

  testWidgets('同步接管不补发过期页码，也不吞掉下一次对该页的指令', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    final events = <int>[];
    await tester.pumpWidget(frame(pages, 300, changed: events.add));
    var took = false;
    pages.addListener(() {
      if (took || pages.page != 1) return;
      took = true;
      pages.jumpToPage(3);
    });
    pages.jumpToPage(1);
    expect(pages.page, 3);
    expect(events, [3]);
    pages.jumpToPage(1);
    expect(events, [3, 1]);
  });

  testWidgets('动画启动通知中跳转，后续窗口不再启动已被接管的动画', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300, second: 200));
    var took = false;
    pages.addListener(() {
      if (took || !pages.isScrolling) return;
      took = true;
      pages.jumpToPage(3);
    });
    final task = pages.animateToPage(1, duration: const .new(milliseconds: 300));
    await tester.pumpAndSettle();
    await task;
    expect(took, isTrue);
    expect(tester.stateList<ScrollState>(view).map((s) => s.offset), [900, 600]);
  });

  for (final animate in [false, true]) {
    testWidgets('共享驱动器由首窗接管，旧命令不再写入次窗：动画=$animate', (tester) async {
      final pages = PageDriver();
      addTearDown(pages.dispose);
      Future<void>? takeover;
      var took = false;
      await tester.pumpWidget(
        frame(
          pages,
          300,
          second: 200,
          changed: (page) {
            if (page != 1 || took) return;
            took = true;
            if (animate) {
              takeover = pages.animateToPage(3, duration: const .new(milliseconds: 300));
            } else {
              pages.jumpToPage(3);
            }
          },
        ),
      );
      pages.jumpToPage(1);
      await tester.pumpAndSettle();
      await takeover;
      expect(tester.stateList<ScrollState>(view).map((s) => s.offset), [900, 600]);
    });
  }

  testWidgets('翻页动画到期交给吸附的当帧换宽，不能退回旧像素对应的页', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300));
    final scroll = tester.state<ScrollState>(view);
    final animation = pages.animateToPage(2, duration: const .new(milliseconds: 500), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 500));
    expect((pages.page, scroll.offset, pages.isScrolling), (2, 600, true));

    await tester.pumpWidget(frame(pages, 600));
    expect((pages.page, scroll.offset, pages.isScrolling), (2, 1200, true));
    await tester.pumpAndSettle();
    await animation;
    expect((pages.page, scroll.offset, pages.isScrolling), (2, 1200, false));
  });

  for (final width in [300.0, 600.0]) {
    testWidgets('松手后 30ms 仍在吸附，宽度 300 → $width 最终停在整页', (tester) async {
      final pages = PageDriver();
      addTearDown(pages.dispose);
      await tester.pumpWidget(frame(pages, 300));
      final scroll = tester.state<ScrollState>(view);
      await tester.drag(view, const .new(-225, 0));
      await tester.pump();
      final released = pages.page!;
      await tester.pump(const .new(milliseconds: 30));
      final moving = pages.page!;
      expect(pages.isScrolling, isTrue);
      expect(moving, allOf(greaterThan(released), lessThan(1)));

      await tester.pumpWidget(frame(pages, width));
      expect(pages.page, closeTo(moving, .0001));
      expect(pages.isScrolling, isTrue);
      await tester.pumpAndSettle();
      expect((pages.page, scroll.offset, pages.isScrolling), (1, width, false));
    });
  }

  for (final driven in [true, false]) {
    testWidgets('吸附中宽度 300 → 0 → 600 仍到达原目标页 driven=$driven', (tester) async {
      final pages = PageDriver();
      addTearDown(pages.dispose);
      await tester.pumpWidget(frame(pages, 300));
      if (driven) {
        final animation = pages.animateToPage(2, duration: const .new(milliseconds: 500), curve: Curves.linear);
        await tester.pump();
        await tester.pump(const .new(milliseconds: 500));
        await animation;
        expect(pages.page, 2);
      } else {
        await tester.drag(view, const .new(-225, 0));
        await tester.pump();
        await tester.pump(const .new(milliseconds: 30));
        expect(pages.page, allOf(greaterThan(.5), lessThan(1)));
      }
      expect(pages.isScrolling, isTrue);
      await tester.pumpWidget(frame(pages, 0));
      expect(pages.page, isNull);
      await tester.pumpWidget(frame(pages, 600));
      await tester.pumpAndSettle();
      expect(pages.page, driven ? 2 : 1);
      expect(tester.state<ScrollState>(view).offset, driven ? 1200 : 600);
      expect(pages.isScrolling, isFalse);
    });
  }

  testWidgets('吸附在零宽期间完成，恢复时保留已停稳的页码', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300));
    await tester.drag(view, const .new(-225, 0));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 30));
    await tester.pumpWidget(frame(pages, 0));
    await tester.pumpAndSettle();
    expect(pages.page, isNull);
    await tester.pumpWidget(frame(pages, 600));
    expect((pages.page, pages.isScrolling), (1, false));
    expect(tester.state<ScrollState>(view).offset, 600);
  });

  testWidgets('共享控制器一侧经过零宽后可反拖接管，另一侧继续吸附', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300, second: 400));
    final second = tester.state<ScrollState>(view.last);
    await tester.drag(view.first, const .new(-225, 0));
    await tester.drag(view.last, const .new(-300, 0));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 30));
    await tester.pumpWidget(frame(pages, 0, second: 400));
    expect(pages.isScrolling, isTrue);
    await tester.pumpWidget(frame(pages, 600, second: 250));
    final first = tester.state<ScrollState>(view.first);
    final resumed = first.offset;
    await tester.drag(view.first, const .new(350, 0));
    await tester.pumpAndSettle();
    expect(resumed, allOf(greaterThan(300), lessThan(600)));
    expect((first.offset, second.offset), (0, 250));
  });

  testWidgets('共享控制器各自吸附，改宽后手指接管一侧不影响另一侧', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300, second: 400));
    final first = tester.state<ScrollState>(view.first);
    final second = tester.state<ScrollState>(view.last);
    await tester.drag(view.first, const .new(-225, 0));
    await tester.drag(view.last, const .new(-300, 0));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 30));
    expect(first.isScrolling.value && second.isScrolling.value, isTrue);
    await tester.pumpWidget(frame(pages, 600, second: 250));
    final finger = await tester.startGesture(tester.getCenter(view.first));
    await finger.moveBy(const .new(20, 0));
    await finger.moveBy(const .new(350, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect((first.offset, second.offset), (0, 250));
  });
}
