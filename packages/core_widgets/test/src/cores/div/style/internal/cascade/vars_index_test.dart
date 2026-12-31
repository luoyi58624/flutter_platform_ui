import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/element/element.dart' show DivElementTestAccess;
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

/// 同一帧的多次 mark 会被 Flutter 合并，只统计 build 次数会漏掉重复派发。
class _Reader extends Builder {
  const _Reader({required this.onMark, required super.builder});

  final VoidCallback onMark;

  @override
  StatelessElement createElement() => _ReaderElement(this);
}

class _ReaderElement extends StatelessElement {
  _ReaderElement(_Reader super.widget);

  @override
  void markNeedsBuild() {
    (widget as _Reader).onMark();
    super.markNeedsBuild();
  }
}

void main() {
  testWidgets('跨块退订和补位不串键，Set 本身也能作为缺失键', (tester) async {
    const edges = [31, 32, 63, 64];
    final keys = List<Object>.generate(104, (i) => i == 31 || i == 32 ? <Object>{#same} : Object());
    final reads = <(int, int?)>[];
    final readers = List.generate(keys.length, (i) {
      return Builder(
        key: ValueKey(i),
        builder: (context) {
          final style = Div.of(context);
          reads.add((i, style.getVar<int>(keys[i])));
          if (i < 100) style.getVar<int>(#shared);
          return const SizedBox.shrink();
        },
      );
    });
    var live = List.generate(100, (i) => i);
    var vars = <Object, Object>{};
    Future<void> check(List<(int, int?)> expected) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Div(
            style: Style(vars: vars),
            child: Wrap(children: [for (final i in live) readers[i]]),
          ),
        ),
      );
      expect(reads, unorderedEquals(expected));
      reads.clear();
    }

    await check([for (final i in live) (i, null)]);
    for (final i in edges) {
      vars = {...vars, keys[i]: i};
      await check([(i, i)]);
    }
    // 同一宿主只留下跨块的四个读者，再补入从未读过 shared 的新读者。
    live = edges;
    await check([]);
    vars = {...vars, #shared: 1};
    await check([for (final i in edges) (i, i)]);
    const added = [100, 101, 102, 103];
    live = [...edges, ...added];
    await check([for (final i in added) (i, null)]);
    vars = {...vars, #shared: 2};
    await check([for (final i in edges) (i, i)]);
    live = added;
    await check([]);
    vars = {keys[102]: 7};
    await check([(102, 7)]);
  });

  testWidgets('同批命中多键只派发一次，读取组合可在单键、稀疏和稠密间反复切换', (tester) async {
    final ids = List.generate(100, (i) => i);
    final marks = <int>[];
    final builds = <int>[];
    final mode = <Object>{#mode};
    final child = Wrap(
      children: [
        for (final i in ids)
          _Reader(
            onMark: () => marks.add(i),
            builder: (context) {
              builds.add(i);
              final style = Div.of(context);
              final width = style.getVar<int>(mode) ?? 0;
              for (var j = 0; j < width; j++) {
                style.getVar<int>((i + j) % 10);
              }
              if (width > 0) style.getVar<int>(i % 10);
              return const SizedBox.shrink();
            },
          ),
      ],
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(child: child),
      ),
    );
    final source = tester.element<DivElement>(find.byType(Div));
    Future<void> check(Map<Object, Object> vars, Iterable<int> expected) async {
      marks.clear();
      builds.clear();
      source.replaceStyleForTest(.new(vars: vars));
      expect(marks, unorderedEquals(expected));
      await tester.pump();
      expect(builds, unorderedEquals(expected));
    }

    await check({mode: 1}, ids);
    await check({mode: 1, 0: 1}, ids.where((i) => i % 10 == 0));
    await check({mode: 10}, ids);
    await check({mode: 10, 0: 2, 9: 2}, ids);
    await check({mode: 2}, ids);
    await check({mode: 2, 0: 3, 1: 3}, ids.where((i) => const {9, 0, 1}.contains(i % 10)));
    await check({}, ids);
    await check({0: 4, 1: 4}, []);
  });

  testWidgets('延期中途加入的同键读者按自己的已见值派发，不影响其他样式源', (tester) async {
    final seen = <(String, int?)>[];
    late BuildContext lateReader;
    var joined = false;
    final early = Builder(
      builder: (context) {
        seen.add(('early', Div.of(context).getVar<int>(#a)));
        return const SizedBox.shrink();
      },
    );
    final lateJoiner = Builder(
      builder: (context) {
        lateReader = context;
        final style = Div.of(context);
        style.textStyle;
        if (joined) seen.add(('late', style.getVar<int>(#a)));
        return const SizedBox.shrink();
      },
    );
    Widget tree([VoidCallback? onLayout]) => Directionality(
      textDirection: .ltr,
      child: Div(
        style: const Style(vars: {#a: 1}),
        child: Row(
          children: [
            early,
            lateJoiner,
            LayoutBuilder(
              builder: (context, constraints) {
                onLayout?.call();
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(tree());
    final source = tester.element<DivElement>(find.byType(Div));
    await tester.pumpWidget(
      tree(() {
        if (joined) return;
        joined = true;
        source.replaceStyleForTest(const .new(vars: {#a: 2}));
        expect(Div.of(lateReader).getVar<int>(#a), 2);
        source.replaceStyleForTest(const .new(vars: {#a: 1}));
      }),
    );
    expect(seen, [('early', 1)]);
    await tester.pump();
    expect(seen, [('early', 1), ('late', 1)]);
    source.replaceStyleForTest(const .new(vars: {#a: 1}, fontSize: 24));
    await tester.pump();
    expect(seen, [('early', 1), ('late', 1), ('late', 1)]);
  });
}
