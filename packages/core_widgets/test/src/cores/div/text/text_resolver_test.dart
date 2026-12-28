import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivBinding, RenderDivTestAccess;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:core_widgets/src/cores/div/text/engine.dart' show TextEngine;
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/rendering.dart' hide TextPainter;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/el_test_app.dart';

class _Result extends ValueNotifier<String> {
  _Result(super.value);
  final _listeners = Set<VoidCallback>.identity();
  int get count => _listeners.length;
  bool broken = false;

  @override
  String get value => broken ? throw StateError('private') : super.value;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    _listeners.remove(listener);
  }
}

class _Resolver implements TextResolver {
  _Resolver(Map<String, String> translations) : results = translations.map((s, t) => MapEntry(s, _Result(t)));
  final Map<String, _Result> results;
  final calls = <String>[];
  _Result operator [](String key) => results[key]!;

  @override
  ValueListenable<String>? resolve(String source) {
    calls.add(source);
    if (source == 'broken') throw StateError('private');
    return results[source];
  }
}

class _OtherView extends TestFlutterView {
  _OtherView({required super.view, required super.display, required super.platformDispatcher});
  @override
  int get viewId => 42;
}

class _CustomSpan extends TextSpan {
  const _CustomSpan() : super(text: 'custom');
}

void main() {
  const key = Key('subject');
  TextEngine engine(WidgetTester tester) => tester.renderObject<RenderDiv>(find.byKey(key)).content! as TextEngine;
  String display(WidgetTester tester) => engine(tester).painterForTest.text!.toPlainText();
  Widget scene(Object? value) => Directionality(
    textDirection: .ltr,
    child: TestFrame(
      child: Div(key: key, child: value),
    ),
  );
  void check(String name, WidgetTesterCallback run) {
    testWidgets(name, (tester) async {
      try {
        await run(tester);
      } finally {
        TextResolver.instance = null;
        await tester.pumpWidget(const TestBox(width: 0, height: 0));
      }
    });
  }

  check('静态节点热开启、同帧切换和关闭都以源文为准，不重建 Element', (tester) async {
    await tester.pumpWidget(scene('Submit'));
    final owner = tester.element(find.byKey(key));
    final initial = engine(tester);
    final first = _Resolver({'Submit': '提交'});
    final second = _Resolver({'Submit': '送信'});
    TextResolver.instance = first;
    TextResolver.instance = first;
    await tester.pump();
    expect(display(tester), '提交');
    expect(first.calls, ['Submit']);
    expect(initial.payload, 'Submit');
    first['Submit'].value = '过期';
    TextResolver.instance = null;
    TextResolver.instance = second;
    await tester.pump();
    expect(first['Submit'].count, 0);
    expect(second.calls, ['Submit']);
    expect(display(tester), '送信');
    TextResolver.instance = null;
    second['Submit'].value = '旧策略';
    await tester.pump();
    expect(second['Submit'].count, 0);
    expect(display(tester), 'Submit');
    expect(tester.element(find.byKey(key)), same(owner));
    expect(engine(tester), same(initial));
  });

  check('纯换字复用排版配置，合并通知，空译文、几何探测和命中保持一致', (tester) async {
    final resolver = _Resolver({'A': 'Hello world'});
    TextResolver.instance = resolver;
    await tester.pumpWidget(scene('A'));
    final subject = engine(tester);
    final host = tester.renderObject<RenderDiv>(find.byKey(key));
    final result = resolver['A'];
    final before = host.debugLayoutCount;
    final content = subject.selectionContent;
    expect(subject.selectionParticipant, isNull, reason: '显式查询选区不代表加入文档');
    expect(content.selectionTextLength, 11);
    expect(content.captureSelectionSource()!.textForRange(const .new(start: 0, end: 1)), 'A');
    expect(subject.hitTestContent(BoxHitTestResult(), const Offset(4, 4)), isTrue);
    BenchmarkProbe.reset();
    result.value = 'B';
    result.value = 'C';
    result.value = 'Hello world';
    await tester.pump();
    expect(host.debugLayoutCount, before);
    result.value = '👋🏽';
    result.value = '你好世界';
    bool? staleHit;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      staleHit = subject.hitTestContent(BoxHitTestResult(), const Offset(4, 4));
    });
    await tester.pump();
    expect(staleHit, isFalse);
    expect(display(tester), '你好世界');
    expect(subject.selectionContent, same(content));
    expect(content.selectionTextLength, 4);
    expect(content.selectionTextForRange(const .new(start: 0, end: 4)), '你好世界');
    expect(subject.hitTestContent(BoxHitTestResult(), const Offset(4, 4)), isTrue);
    expect(host.debugLayoutCount, before + 1);
    expect(BenchmarkProbe.textPainterConfigureCount, 0);
    for (var i = 0; i < 100; i++) {
      final constraints = BoxConstraints(maxWidth: 200 + i.toDouble());
      expect(host.getDryLayout(constraints), host.size);
      expect(host.getMaxIntrinsicWidth(100), host.size.width);
      expect(host.getDryBaseline(constraints, TextBaseline.alphabetic), isNotNull);
    }
    expect(resolver.calls, ['A']);
    expect(result.count, 1);
    result.value = '';
    await tester.pump();
    expect(content.selectionTextLength, 0);
    expect(subject.hitTestContent(BoxHitTestResult(), const Offset(4, 4)), isFalse);
    result.value = 'a\nb';
    await tester.pump();
    expect(display(tester), 'a\nb');
    expect(subject.payload, 'A');
  });

  check('ValueListenable 快速 A → B → A、相同译文换源和内容切换会撤下旧绑定', (tester) async {
    final source = ValueNotifier<Object?>('A');
    addTearDown(source.dispose);
    final resolver = _Resolver({'A': '显示', 'B': '显示'});
    TextResolver.instance = resolver;
    await tester.pumpWidget(scene(source));
    final old = resolver['A'];
    old.value = '待提交';
    source.value = 'B';
    expect(old.count, 0);
    expect(resolver['B'].count, 1);
    resolver.results['A'] = _Result('新 A');
    source.value = 'A';
    old.value = '过期';
    resolver['B'].value = '过期 B';
    await tester.pump();
    expect(display(tester), '新 A');
    expect(resolver.calls, ['A', 'B', 'A']);
    resolver['A'].value = '排队';
    source.value = const TestBox(width: 0, height: 0);
    await tester.pump();
    expect(resolver['A'].count, 0);
    source.value = 'B';
    await tester.pump();
    expect(display(tester), '过期 B');
    source.value = null;
    await tester.pump();
    expect(resolver['B'].count, 0);
  });

  check('叶子样式和 locale 实时更新，显式读法、交互和混排整段跳过', (tester) async {
    final resolver = _Resolver({'PIN': '密码'});
    TextResolver.instance = resolver;
    const span = TextSpan(
      text: 'PIN',
      locale: Locale('en'),
      mouseCursor: SystemMouseCursors.click,
      semanticsIdentifier: 'id',
    );
    await tester.pumpWidget(scene(span));
    expect(display(tester), '密码');
    TextSpan leaf() => engine(tester).structure.span as TextSpan;
    expect(leaf().semanticsIdentifier, 'id');
    expect(leaf().mouseCursor, SystemMouseCursors.click);
    await tester.pumpWidget(
      scene(
        const TextSpan(
          text: 'PIN',
          locale: Locale('fr'),
          mouseCursor: SystemMouseCursors.click,
          semanticsIdentifier: 'id',
        ),
      ),
    );
    expect(leaf().locale, const Locale('fr'));
    await tester.pumpWidget(scene(const TextSpan(text: 'PIN', style: TextStyle(fontSize: 33))));
    expect(leaf().style!.fontSize, 33);
    expect(resolver.calls, ['PIN']);
    await tester.pumpWidget(scene(const TextSpan(text: 'PIN', style: TextStyle(fontSize: 33), spellOut: true)));
    expect(resolver['PIN'].count, 0);
    expect(display(tester), 'PIN');
    await tester.pumpWidget(scene(const TextSpan(text: 'PIN', style: TextStyle(fontSize: 33))));
    expect(resolver['PIN'].count, 1);
    final tap = TapGestureRecognizer();
    addTearDown(tap.dispose);
    for (final value in <Object>[
      TextSpan(text: 'PIN', recognizer: tap),
      TextSpan(text: 'PIN', onEnter: (_) {}),
      const TextSpan(text: 'PIN', semanticsLabel: 'access'),
      const _CustomSpan(),
      const TextSpan(children: [TextSpan(text: 'PIN')]),
      ['PIN', 'PIN'],
      123,
      Object(),
      '',
      const IconData(65),
    ]) {
      await tester.pumpWidget(scene(value));
      expect(resolver['PIN'].count, 0);
    }
    expect(resolver.calls, ['PIN', 'PIN']);
    await tester.pumpWidget(
      scene(
        const TextSpan(
          children: [
            TextSpan(text: 'PIN'),
            WidgetSpan(child: Div(child: 'PIN')),
          ],
        ),
      ),
    );
    expect(engine(tester).structure.spans, hasLength(1));
    expect(resolver['PIN'].count, 1, reason: '仅行内真实 Widget 自身参与');
  });

  check('Text、显式语义和共享订阅；独立段落和 painter 不受影响', (tester) async {
    final resolver = _Resolver({'Submit': '提交'});
    TextResolver.instance = resolver;
    const other = Key('explicit');
    await tester.pumpWidget(
      ElTestApp(
        home: Column(
          children: [
            const Div(key: key, child: 'Submit'),
            Div(
              key: other,
              semantics: Semantics(label: 'Explicit'),
              child: 'Submit',
            ),
            const Text('Submit'),
            const Text.rich(TextSpan(text: 'rich')),
            const PlainParagraph(TextSpan(text: 'Flutter')),
          ],
        ),
      ),
    );
    final independent = TextPainter(textDirection: .ltr)
      ..setText(const TextSpan(text: 'private'))
      ..layout();
    independent.dispose();
    expect(resolver.calls, ['Submit', 'Submit', 'Submit']);
    expect(resolver['Submit'].count, 3);
    expect(tester.getSemantics(find.byKey(key)).label, '提交');
    expect(tester.getSemantics(find.byKey(other)).label, 'Explicit');
    resolver['Submit'].value = '确认';
    await tester.pump();
    expect(tester.getSemantics(find.byKey(key)).label, '确认');
    expect(tester.getSemantics(find.byKey(other)).label, 'Explicit');
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
    expect(resolver['Submit'].count, 0);
  });

  check('100 处共享同一结果，释放其余节点后最后一个订阅继续刷新', (tester) async {
    final resolver = _Resolver({'A': 'a'});
    TextResolver.instance = resolver;
    Widget tree(int count) => Directionality(
      textDirection: .ltr,
      child: Stack(
        children: [for (var i = 0; i < count; i++) Div(key: i == 0 ? key : ValueKey(i), child: 'A')],
      ),
    );
    await tester.pumpWidget(tree(100));
    expect(resolver['A'].count, 100);
    await tester.pumpWidget(tree(1));
    expect(resolver['A'].count, 1);
    resolver['A'].value = 'b';
    await tester.pump();
    expect(display(tester), 'b');
    await tester.pumpWidget(tree(0));
    expect(resolver['A'].count, 0);
  });

  check('GlobalKey 换父与同帧换字：不丢字重轴，重挂采用新环境且只保留一个监听', (tester) async {
    final previous = TextPainter.fontWeightResolver;
    addTearDown(() => TextPainter.fontWeightResolver = previous);
    TextPainter.fontWeightResolver = (_) => 640;
    final id = GlobalKey();
    final resolver = _Resolver({'River': '河流'});
    TextResolver.instance = resolver;
    final axes = [FontVariation.weight(520), const FontVariation('wdth', 90)];
    Widget tree(bool moved) {
      final div = Div(
        key: id,
        style: Style(fontVariationSettings: axes, fontSize: moved ? 16 : 14),
        child: 'River',
      );
      return Directionality(
        textDirection: .ltr,
        child: Row(
          children: [
            MediaQuery(data: const MediaQueryData(), child: moved ? const TestBox() : div),
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: moved ? div : const TestBox(),
            ),
          ],
        ),
      );
    }

    await tester.pumpWidget(tree(false));
    final subject = tester.renderObject<RenderDiv>(find.byKey(id)).content! as TextEngine;
    final result = resolver['River'];
    for (final moved in [false, true, false]) {
      result.value = moved ? 'River\n河流' : '河畔';
      await tester.pumpWidget(tree(moved));
      final root = subject.painterForTest.text! as TextSpan;
      expect(root.toPlainText(), result.value);
      expect(root.children!.single.style!.fontVariations, axes);
      expect(root.children!.single.style!.fontSize, moved ? 16 : 14);
      expect(subject.painterForTest.textScaler.scale(10), moved ? 20 : 10);
      expect(result.count, 1);
    }
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
    expect(result.count, 0);
  });

  check('脱树、重新挂载、已挂空宿主新增和直接 dispose', (tester) async {
    final resolver = _Resolver({'A': 'a'});
    TextResolver.instance = resolver;
    await tester.pump();
    final owner = PipelineOwner();
    final host = RenderDiv.resolved(.initial, child: 'A');
    final result = resolver['A'];
    expect(result.count, 0);
    owner.rootNode = host;
    expect(result.count, 1);
    expect((host.content! as TextEngine).semanticsTextLabel, 'a');
    result.value = '离树更新';
    owner.rootNode = null;
    expect(result.count, 0);
    await tester.pump();
    owner.rootNode = host;
    expect((host.content! as TextEngine).semanticsTextLabel, '离树更新');
    host.updateContent(null);
    expect(result.count, 0);
    host.updateContent('A');
    expect(result.count, 1);
    owner.rootNode = null;
    TextResolver.instance = null;
    owner.rootNode = host;
    expect((host.content! as TextEngine).semanticsTextLabel, 'A');
    owner.rootNode = null;
    host.dispose();
    owner.dispose();
  });

  check('同步解析或异步值读取失败，脱敏并局部回退、不影响兄弟', (tester) async {
    final resolver = _Resolver({'A': 'a', 'B': 'b'});
    TextResolver.instance = resolver;
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Column(
          children: [
            Div(child: 'broken'),
            Div(key: key, child: 'A'),
            Div(child: 'B'),
          ],
        ),
      ),
    );
    expect(tester.takeException().toString(), allOf(contains('解析器'), isNot(contains('private'))));
    expect(display(tester), 'a');
    resolver['A']
      ..broken = true
      ..value = 'private';
    resolver['B'].value = 'good';
    await tester.pump();
    expect(tester.takeException().toString(), isNot(contains('private')));
    expect(display(tester), 'A');
    expect(resolver['A'].count, 0);
    expect(tester.getSemantics(find.bySemanticsLabel('good')).label, 'good');
  });

  check('运行中切换覆盖所有渲染根，过滤不引起额外布局', (tester) async {
    final first = tester.view;
    final second = _OtherView(view: first, display: first.display, platformDispatcher: tester.platformDispatcher);
    Widget body(Key k) => Directionality(
      textDirection: .ltr,
      child: Div(key: k, child: 'A'),
    );
    const other = Key('other');
    await tester.pumpWidget(
      ViewCollection(
        views: [
          View(view: first, child: body(key)),
          View(view: second, child: body(other)),
        ],
      ),
      wrapWithView: false,
    );
    final host = tester.renderObject<RenderDiv>(find.byKey(key));
    final layouts = host.debugLayoutCount;
    final miss = _Resolver({});
    TextResolver.instance = miss;
    await tester.pump();
    expect(miss.calls, ['A', 'A']);
    expect(host.debugLayoutCount, layouts);
    final resolver = _Resolver({'A': 'a'});
    TextResolver.instance = resolver;
    await tester.pump();
    expect(display(tester), 'a');
    expect((tester.renderObject<RenderDiv>(find.byKey(other)).content! as TextEngine).semanticsTextLabel, 'a');
    expect(resolver['A'].count, 2);
    TextResolver.instance = null;
    await tester.pump();
    expect(resolver['A'].count, 0);
  });
}
