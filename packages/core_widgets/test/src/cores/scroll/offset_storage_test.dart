import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

class _Storage extends PageStorageBucket {
  final writes = <Object?>[];

  @override
  void writeState(BuildContext context, Object? data, {Object? identifier}) {
    writes.add(data);
    super.writeState(context, data, identifier: identifier);
  }
}

void main() {
  _Binding();
  ScrollState state(WidgetTester tester) => tester.state<ScrollState>(find.byType(Scroll));

  Widget host(Widget child) => EventEngin.root(
    child: Directionality(
      textDirection: .ltr,
      child: Center(child: SizedBox(width: 300, height: 500, child: child)),
    ),
  );

  Widget plane({Axis axis = .vertical, double width = 3000, double height = 3000, bool keep = false}) => Scroll(
    key: const PageStorageKey('plane'),
    restorationId: 'list',
    initialPixels: 7,
    scrollAxis: axis,
    overflowX: true,
    overflowY: true,
    keepOffset: keep,
    physics: .clamp,
    scrollbar: const NoScrollbar(),
    children: [SizedBox(width: width, height: height)],
  );

  for (final from in Axis.values) {
    testWidgets('双轴热切 ${from.name} 主轴首帧和 PageStorage 重挂保持同一 XY', (tester) async {
      final storage = _Storage();
      Widget mount(Axis axis) => host(
        PageStorage(
          bucket: storage,
          child: plane(axis: axis, width: 800, height: 1200, keep: true),
        ),
      );
      await tester.pumpWidget(mount(from));
      final before = state(tester);
      await before.scrollTo(x: 130, y: 370);
      await tester.pumpAndSettle();
      const xy = Offset(130, 370);
      expect(before.offset2D, xy);
      storage.writes.clear();
      final channel = before.offset2DListenable;
      final changes = <Offset>[];
      channel.addListener(() => changes.add(channel.value));
      final axis = flipAxis(from);
      await tester.pumpWidget(mount(axis));
      expect(state(tester), same(before));
      expect(before.axis, axis);
      expect(before.offset2D, xy);
      expect(before.offsetListenable.value, axis == .horizontal ? 130 : 370);
      expect(channel.value, xy);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(storage.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(mount(axis));
      expect(state(tester), isNot(same(before)));
      expect(state(tester).offset2D, xy);
    });

    testWidgets('关闭 PageStorage，热切 ${from.name} 主轴后系统按物理 XY 恢复', (tester) async {
      var axis = from;
      Widget mount() => RootRestorationScope(
        restorationId: 'root',
        child: Builder(builder: (_) => host(plane(axis: axis))),
      );
      await tester.pumpWidget(mount());
      await tester.pumpAndSettle();
      final before = state(tester);
      await before.scrollTo(x: 188, y: 302);
      axis = flipAxis(from);
      await tester.pumpWidget(mount());
      expect(state(tester), same(before));
      expect(before.offset2D, const Offset(188, 302));
      await tester.restartAndRestore();
      await tester.pumpAndSettle();
      expect(state(tester), isNot(same(before)));
      expect(state(tester).axis, axis);
      expect(state(tester).offset2D, const Offset(188, 302));
    });

    testWidgets('系统恢复从 ${from.name} 切换主轴保留物理 XY，不依赖 PageStorage', (tester) async {
      var axis = from;
      await tester.pumpWidget(
        RootRestorationScope(
          restorationId: 'root',
          child: Builder(builder: (_) => host(plane(axis: axis))),
        ),
      );
      await tester.pumpAndSettle();
      final before = state(tester);
      await before.scrollTo(x: 188, y: 302);
      await tester.pumpAndSettle();
      expect(before.offset2D, const Offset(188, 302));
      axis = flipAxis(from);
      await tester.restartAndRestore();
      await tester.pumpAndSettle();
      final restored = state(tester);
      expect(restored, isNot(same(before)));
      expect(restored.axis, axis);
      expect(restored.offset2D, const Offset(188, 302));
      expect(restored.offset, axis == .vertical ? 302 : 188);
    });
  }

  testWidgets('换轴停止旧动画并按新范围夹断，只保存双轴最终值', (tester) async {
    final storage = _Storage();
    Widget mount({bool small = false}) => host(
      PageStorage(
        bucket: storage,
        child: small ? plane(axis: .horizontal, width: 350, height: 650, keep: true) : plane(keep: true),
      ),
    );
    await tester.pumpWidget(mount());
    final scroll = state(tester);
    await scroll.scrollTo(x: 130, y: 370);
    storage.writes.clear();
    final motion = scroll.scrollTo(x: 500, y: 800, duration: const .new(seconds: 1));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    expect(scroll.isScrolling.value, isTrue);
    await tester.pumpWidget(mount(small: true));
    await motion;
    expect(scroll.isScrolling.value, isFalse);
    expect(scroll.offset2D, const Offset(50, 150));
    expect(storage.writes, [const Offset(50, 150)]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(mount());
    expect(state(tester).offset2D, const Offset(50, 150));
  });

  for (final cross in [null, 122.0]) {
    testWidgets('无轴标记的旧系统数据沿用主副轴含义 crossPixels=$cross', (tester) async {
      var legacy = true;
      await tester.pumpWidget(
        RootRestorationScope(
          restorationId: 'root',
          child: Builder(
            builder: (_) => legacy
                ? RestorationScope(
                    restorationId: 'list',
                    child: Builder(
                      builder: (context) {
                        final bucket = RestorationScope.of(context);
                        bucket.write('pixels', 318.0);
                        if (cross != null) bucket.write('crossPixels', cross);
                        return const SizedBox();
                      },
                    ),
                  )
                : host(plane()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      legacy = false;
      await tester.restartAndRestore();
      await tester.pumpAndSettle();
      expect(state(tester).offset2D, Offset(cross ?? 0, 318));
    });
  }

  for (final keep in [true, false]) {
    testWidgets('静止收缩后重挂只记住最终夹断值 keepOffset=$keep', (tester) async {
      final storage = _Storage();
      Widget mount(double height) => host(
        PageStorage(
          bucket: storage,
          child: Scroll(
            key: const PageStorageKey('article'),
            keepOffset: keep,
            physics: .clamp,
            scrollbar: const NoScrollbar(),
            children: [SizedBox(height: height)],
          ),
        ),
      );
      await tester.pumpWidget(mount(2000));
      final before = state(tester);
      before.jumpTo(1000);
      await tester.pumpAndSettle();
      storage.writes.clear();
      await tester.pumpWidget(mount(600));
      expect(before.offset, 100);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(mount(2000));
      expect(state(tester), isNot(same(before)));
      expect(state(tester).offset, keep ? 100 : 0);
      expect(storage.writes, keep ? [100] : isEmpty);
    });
  }

  testWidgets('不启用 PageStorage 时双轴同帧夹断仍更新系统恢复数据', (tester) async {
    var small = false;
    Widget mount() => RootRestorationScope(
      restorationId: 'root',
      child: Builder(builder: (_) => host(small ? plane(width: 350, height: 650) : plane())),
    );
    await tester.pumpWidget(mount());
    await tester.pumpAndSettle();
    await state(tester).scrollTo(x: 420, y: 1100);
    await tester.pumpAndSettle();
    small = true;
    await tester.pumpWidget(mount());
    expect(state(tester).offset2D, const Offset(50, 150));
    small = false;
    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(state(tester).offset2D, const Offset(50, 150));
  });
}
