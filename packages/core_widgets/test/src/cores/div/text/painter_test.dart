import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/painting.dart' as flutter show TextPainter, TextStyle;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/div_test_api.dart';

const _black = Color(0xFF000000);
const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

List<PlaceholderDimensions> _dims(double width) => [
  PlaceholderDimensions(size: Size(width, 10), alignment: PlaceholderAlignment.middle),
];

TextSpan _span(Color color) => TextSpan(
  text: 'overlay ',
  style: flutter.TextStyle(fontSize: 14, color: color),
  children: const [
    WidgetSpan(child: TestBox()),
    TextSpan(text: ' tail'),
  ],
);

TextPainter _laidOut({double maxWidth = 100}) {
  final painter = TextPainter(text: _span(_black), textDirection: TextDirection.ltr)
    ..setPlaceholderDimensions(_dims(10))
    ..layout(maxWidth: maxWidth);
  addTearDown(painter.dispose);
  return painter;
}

Color? _foreground(flutter.TextPainter painter) => (painter.text! as TextSpan).style!.foreground?.color;

class _RecordingCanvas implements Canvas {
  final calls = <Object>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName);
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('主排版按 Flutter 的实际失效重排，换色和测量副本均不消耗主布局次数', () {
    final painter = TextPainter(textDirection: .ltr)
      ..text = const TextSpan(
        text: 'Ag',
        style: .new(color: _black),
      )
      ..layout(minWidth: 120, maxWidth: 120);
    addTearDown(painter.dispose);
    expect(painter.hasLayout, isTrue);
    expect(painter.debugLayoutCount, 1);
    painter.text = const TextSpan(
      text: 'Ag',
      style: .new(color: _red),
    );
    expect(painter.hasLayout, isTrue);
    painter.refreshLayout();
    painter.syncMeasurer().layout(maxWidth: 60);
    expect(painter.debugLayoutCount, 1);

    painter.textWidthBasis = .longestLine;
    expect(painter.hasLayout, isFalse);
    painter.refreshLayout();
    expect(painter.width, 120);
    expect(painter.debugLayoutCount, 2);
    painter.text = const TextSpan(
      text: 'Ag',
      style: .new(color: _red, fontSize: 20),
    );
    expect(painter.hasLayout, isFalse);
    painter.refreshLayout();
    expect(painter.width, 120);
    expect(painter.debugLayoutCount, 3);
    painter.markNeedsLayout();
    expect(painter.hasLayout, isFalse);
  });

  test('覆盖层复制段落参数、占位尺寸与排版约束，只替换字色并清除文字背景', () {
    final painter = TextPainter(
      text: const TextSpan(
        text: '选中字色覆盖层需要与正文排版一致',
        style: flutter.TextStyle(fontSize: 14, color: _black, backgroundColor: Color(0xFFFFFF00)),
        children: [
          WidgetSpan(child: TestBox()),
          TextSpan(text: '尾部文字继续换行直到超过最大行数'),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: const TextScaler.linear(1.5),
      maxLines: 2,
      ellipsis: '…',
      locale: const Locale('zh'),
      strutStyle: const StrutStyle(fontSize: 16, height: 1.4),
      textWidthBasis: TextWidthBasis.longestLine,
      textHeightBehavior: const TextHeightBehavior(applyHeightToFirstAscent: false),
    );
    addTearDown(painter.dispose);
    painter
      ..setPlaceholderDimensions(_dims(20))
      ..layout(minWidth: 40, maxWidth: 120);

    final overlay = painter.selectionOverlay(_red);
    expect(overlay.textAlign, painter.textAlign);
    expect(overlay.textDirection, painter.textDirection);
    expect(overlay.textScaler, painter.textScaler);
    expect(overlay.maxLines, painter.maxLines);
    expect(overlay.ellipsis, painter.ellipsis);
    expect(overlay.locale, painter.locale);
    expect(overlay.strutStyle, painter.strutStyle);
    expect(overlay.textWidthBasis, painter.textWidthBasis);
    expect(overlay.textHeightBehavior, painter.textHeightBehavior);
    expect(painter.didExceedMaxLines, isTrue);
    expect(overlay.didExceedMaxLines, isTrue);
    expect(overlay.size, painter.size);
    expect(overlay.computeLineMetrics().length, painter.computeLineMetrics().length);
    expect(overlay.inlinePlaceholderBoxes, painter.inlinePlaceholderBoxes);
    const range = TextSelection(baseOffset: 0, extentOffset: 12);
    expect(overlay.getBoxesForSelection(range), painter.getBoxesForSelection(range));
    final style = (overlay.text! as TextSpan).style!;
    expect(style.foreground!.color, _red);
    expect(style.background!.color, const Color(0x00000000));
  });

  test('文本、段落参数、占位尺寸或约束变化后重建覆盖层，未变化时复用', () {
    var maxWidth = 100.0;
    final painter = _laidOut(maxWidth: maxWidth);
    var overlay = painter.selectionOverlay(_red);
    final steps = <(String, void Function(), bool)>[
      (
        '等价的新文本与相同参数',
        () {
          painter
            ..text = _span(_black)
            ..textAlign = TextAlign.start
            ..setPlaceholderDimensions(_dims(10));
        },
        false,
      ),
      ('对齐方式', () => painter.textAlign = TextAlign.center, true),
      ('只改字色的文本', () => painter.text = _span(_blue), true),
      ('宽度基准', () => painter.textWidthBasis = TextWidthBasis.longestLine, true),
      ('占位尺寸', () => painter.setPlaceholderDimensions(_dims(20)), true),
      ('排版约束', () => maxWidth = 80, true),
      ('手动作废排版', painter.markNeedsLayout, true),
    ];
    for (final (name, mutate, rebuild) in steps) {
      mutate();
      painter.layout(maxWidth: maxWidth);
      final next = painter.selectionOverlay(_red);
      expect(identical(next, overlay), !rebuild, reason: name);
      expect(overlay.debugDisposed, rebuild, reason: name);
      expect(next.size, painter.size, reason: name);
      overlay = next;
    }
  });

  test('字色不变时复用覆盖层，换色后重建', () {
    BenchmarkProbe.reset();
    final painter = _laidOut();
    final red = painter.selectionOverlay(_red);
    expect(_foreground(red), _red);
    expect(painter.selectionOverlay(_red), same(red));
    final blue = painter.selectionOverlay(_blue);
    expect(blue, isNot(same(red)));
    expect(red.debugDisposed, isTrue);
    expect(_foreground(blue), _blue);
    // 不替换字色时保留原前景，仍清除文字背景。
    expect(_foreground(painter.selectionOverlay(null)), isNull);
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 3);
  });

  test('换成不含占位的文本后，覆盖层不转交父类保留的旧占位尺寸', () {
    final painter = _laidOut();
    painter.selectionOverlay(_red);
    painter
      ..text = const TextSpan(text: 'plain text')
      ..setPlaceholderDimensions(const [])
      ..layout(maxWidth: 100);
    final overlay = painter.selectionOverlay(_red);
    expect(overlay.inlinePlaceholderBoxes, isEmpty);
    expect(overlay.size, painter.size);
  });

  test('测量副本复制文本与段落参数，独立排版并随排版器释放', () {
    final painter = TextPainter(
      text: _span(_black),
      textAlign: TextAlign.end,
      textDirection: TextDirection.rtl,
      textScaler: const TextScaler.linear(1.2),
      maxLines: 3,
      ellipsis: '…',
      locale: const Locale('ja'),
      strutStyle: const StrutStyle(fontSize: 12),
      textWidthBasis: TextWidthBasis.longestLine,
      textHeightBehavior: const TextHeightBehavior(applyHeightToLastDescent: false),
    )..setPlaceholderDimensions(_dims(10));
    painter.layout(maxWidth: 200);
    final size = painter.size;
    final overlay = painter.selectionOverlay(_red);

    final measurer = painter.syncMeasurer();
    expect(measurer, same(painter.measurer));
    expect(measurer.text, same(painter.text));
    expect(measurer.textAlign, painter.textAlign);
    expect(measurer.textDirection, painter.textDirection);
    expect(measurer.textScaler, painter.textScaler);
    expect(measurer.maxLines, painter.maxLines);
    expect(measurer.ellipsis, painter.ellipsis);
    expect(measurer.locale, painter.locale);
    expect(measurer.strutStyle, painter.strutStyle);
    expect(measurer.textWidthBasis, painter.textWidthBasis);
    expect(measurer.textHeightBehavior, painter.textHeightBehavior);

    measurer
      ..setPlaceholderDimensions(_dims(30))
      ..layout(maxWidth: 40);
    expect(painter.size, size);
    expect(painter.selectionOverlay(_red), same(overlay));
    expect(painter.syncMeasurer(), same(measurer));

    painter.dispose();
    expect(measurer.debugDisposed, isTrue);
    expect(overlay.debugDisposed, isTrue);
  });

  test('选区绘制顺序为选区外正文、选区背景、选区内覆盖层', () {
    final painter = _laidOut();
    List<Object> record(List<Rect> rects, {Color? background, bool full = false}) {
      final canvas = _RecordingCanvas();
      painter.paintWithSelection(
        canvas,
        Offset.zero,
        rects,
        selectionColor: background,
        selectedTextColor: _red,
        full: full,
        paintLayer: (_, layer, _) => canvas.calls.add(identical(layer, painter) ? 'text' : 'overlay'),
      );
      return canvas.calls;
    }

    const rects = [Rect.fromLTWH(0, 0, 10, 10), Rect.fromLTWH(0, 10, 20, 10)];
    expect(record(const []), ['text']);
    expect(record(rects), [#save, #clipRect, #clipRect, 'text', #restore, #save, #clipPath, 'overlay', #restore]);
    expect(record(rects, background: _blue), [
      #save,
      #clipRect,
      #clipRect,
      'text',
      #restore,
      #drawRect,
      #drawRect,
      #save,
      #clipPath,
      'overlay',
      #restore,
    ]);
    expect(record(rects, background: _blue, full: true), [#drawRect, #drawRect, 'overlay']);
  });

  testWidgets('文本引擎的固有尺寸与 dry layout 复用已解析文本，不改动正式排版', (tester) async {
    const key = ValueKey('measured-text');
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: Div(key: key, style: Style(fontSize: 14), child: '固有尺寸测量文本'),
          ),
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final painter = (render.content as TextEngine?)!.painterForTest;
    final size = painter.size;

    expect(render.getMaxIntrinsicWidth(double.infinity), painter.maxIntrinsicWidth);
    expect(painter.measurer.text, same(painter.text));
    final dry = render.getDryLayout(const BoxConstraints(maxWidth: 40));
    expect(dry.width, lessThanOrEqualTo(40));
    expect(dry.height, greaterThan(size.height));
    expect(painter.measurer.text, same(painter.text));
    expect(painter.size, size);
  });
}
