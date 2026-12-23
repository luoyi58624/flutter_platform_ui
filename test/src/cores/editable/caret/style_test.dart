import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/editable/rendering/line.dart' show EditableLine, RenderEditableLine;
import 'package:base_ui/src/cores/selection/core/host.dart' show SelectionHost;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../../selection/support/el_test_app.dart';
import '../support/caret_paint.dart';
import '../support/selection_probe.dart';

const _black = Color(0xff000000);
const _red = Color(0xffcc3300);
const _blue = Color(0xff3355cc);
const _ms = Duration(milliseconds: 1);

enum _Kind { input, editor }

/// 一个被测编辑器：探针、焦点与构建方式。BehaviorInput 取多行（缺省），CoreEditor 取换行模式。
class _Harness {
  _Harness(this.kind, String text, {bool singleLine = false}) : probe = EditorProbe(text: text, singleLine: singleLine);

  final _Kind kind;
  final EditorProbe probe;
  final FocusNode focus = FocusNode();

  ElEditableViewState<ElEditableView> get state => probe.state;

  Widget build(EditingStyle style, {bool readOnly = false, Color? selectionHandleColor}) => switch (kind) {
    _Kind.input => probe.editableText(
      readOnly: readOnly,
      selectionHandleColor: selectionHandleColor,
      focusNode: focus,
      style: style,
    ),
    _Kind.editor => probe.editor(
      readOnly: readOnly,
      selectionHandleColor: selectionHandleColor,
      focusNode: focus,
      style: style,
    ),
  };

  /// 当前逻辑光标，换到光标叠层坐标。
  Rect get logicalCaret => globalRectInCaretLayer(probe, probe.caretRectGlobal()!);

  RenderEditableLine line(WidgetTester tester, [int index = 0]) =>
      tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).singleWhere((line) => line.index == index);
}

Widget _host(
  Widget child, {
  double width = 300,
  double? height = 120,
  bool disableAnimations = false,
  bool tickerEnabled = true,
}) => ElTestApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
      child: TickerMode(
        enabled: tickerEnabled,
        child: ElView(
          style: ElStyle(alignment: Alignment.topLeft),
          child: TestBox(
            width: width,
            height: height,
            child: ElView(
              style: const ElStyle(fontSize: 14, color: _black),
              child: child,
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<_Harness> _mount(
  WidgetTester tester,
  _Kind kind, {
  String text = 'abcdef',
  ElCaretStyle caret = const ElCaretStyle(),
  EditingStyle? style,
  bool focus = true,
  double width = 300,
  double? height = 120,
  bool disableAnimations = false,
}) async {
  final harness = _Harness(kind, text);
  addTearDown(() async {
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
    harness.focus.dispose();
  });
  await tester.pumpWidget(
    _host(
      harness.build(style ?? EditingStyle(caretStyle: caret)),
      width: width,
      height: height,
      disableAnimations: disableAnimations,
    ),
  );
  if (focus) {
    harness.focus.requestFocus();
    await tester.pump();
    await tester.pump();
  }
  return harness;
}

/// 改一次选区让闪烁从此刻重新开始计时。
Future<void> _restart(WidgetTester tester, _Harness harness, int offset) async {
  harness.probe.collapseTo(offset);
  await tester.pump();
}

/// 断言当前亮或灭：亮时叠层画出光标，灭时不画。
void _expectLit(_Harness harness, bool lit, {String? reason}) {
  expect(harness.state.debugCaretOpacity, lit ? 1 : 0, reason: reason);
  expect(paintedCarets(harness.probe), lit ? hasLength(1) : isEmpty, reason: reason);
}

Color _handleColor(WidgetTester tester) => tester.widget<SelectionHost>(find.byType(SelectionHost)).handleColor;

void main() {
  for (final kind in _Kind.values) {
    group('$kind', () {
      testWidgets('1 外观：叠层以 rrect 绘制，行尾按宽度留位，caretGeometry 取同一宽度', (tester) async {
        final harness = await _mount(tester, kind, caret: const ElCaretStyle(color: _red, width: 3, radius: 1.5));
        await _restart(tester, harness, 3);
        final carets = paintedCarets(harness.probe);
        expect(carets, hasLength(1));
        final painted = carets.single;
        expect(painted.color.toARGB32(), _red.toARGB32());
        expect(painted.rrect.tlRadiusX, 1.5);
        expect(painted.rrect.brRadiusY, 1.5);
        expect(painted.rrect.width, closeTo(3, 0.01));
        expect(painted.rrect.outerRect, rectCloseTo(harness.logicalCaret));
        final line = harness.line(tester);
        expect(line.scope.config.caretWidth, 3);
        expect(line.naturalWidth, line.lineLayout.painter.maxIntrinsicWidth.ceilToDouble() + 3);
        expect(harness.probe.caretGeometry.value!.width, closeTo(3, 0.01));
        // 正文行不再自己画光标。
        expect(line, isNot(paints..rect(color: _red)));
        expect(line, isNot(paints..rrect(color: _red)));
      });

      testWidgets('2 offset 只影响绘制，caretGeometry 与输入法光标矩形不变', (tester) async {
        final harness = await _mount(tester, kind, caret: const ElCaretStyle(offset: Offset(0, 2)));
        await _restart(tester, harness, 2);
        await tester.pump();
        final logical = harness.logicalCaret;
        expectCaretPainted(harness.probe, logical.shift(const Offset(0, 2)));
        expect(harness.probe.caretGeometry.value, rectCloseTo(harness.probe.caretRectGlobal()!));
        final local = harness.probe.caretRectInEditor()!;
        final setCaretRect = tester.testTextInput.log.lastWhere((call) => call.method == 'TextInput.setCaretRect');
        final args = (setCaretRect.arguments as Map).cast<String, dynamic>();
        expect(
          Rect.fromLTWH(
            (args['x'] as num).toDouble(),
            (args['y'] as num).toDouble(),
            (args['width'] as num).toDouble(),
            (args['height'] as num).toDouble(),
          ),
          rectCloseTo(local),
        );
      });

      testWidgets('3 闪烁周期：亮 300 灭 200，输入后保持 300', (tester) async {
        final harness = await _mount(
          tester,
          kind,
          caret: const ElCaretStyle(
            blink: ElCaretBlink(
              onDuration: Duration(milliseconds: 300),
              offDuration: Duration(milliseconds: 200),
              resumeDelay: Duration(milliseconds: 300),
            ),
          ),
        );
        await _restart(tester, harness, 1);
        expect(harness.state.debugBlinkActive, isTrue);
        _expectLit(harness, true, reason: 't=0');
        await tester.pump(_ms * 299);
        _expectLit(harness, true, reason: 't=299');
        await tester.pump(_ms);
        _expectLit(harness, false, reason: 't=300');
        await tester.pump(_ms * 199);
        _expectLit(harness, false, reason: 't=499');
        await tester.pump(_ms);
        _expectLit(harness, true, reason: 't=500');
        await tester.pump(_ms * 299);
        _expectLit(harness, true, reason: 't=799');
        await tester.pump(_ms);
        _expectLit(harness, false, reason: 't=800');
        await tester.pump(_ms * 200);
        _expectLit(harness, true, reason: 't=1000');
      });

      testWidgets('3b 缺省节奏等同旧实现：亮灭各 500ms，输入后保持 500ms', (tester) async {
        final harness = await _mount(tester, kind);
        await _restart(tester, harness, 1);
        await tester.pump(_ms * 499);
        _expectLit(harness, true);
        await tester.pump(_ms);
        _expectLit(harness, false);
        await tester.pump(_ms * 499);
        _expectLit(harness, false);
        await tester.pump(_ms);
        _expectLit(harness, true);
      });

      testWidgets('4 输入、方向键与指针按下都重置计时，期间保持常亮', (tester) async {
        final harness = await _mount(
          tester,
          kind,
          caret: const ElCaretStyle(
            motionDuration: Duration.zero,
            blink: ElCaretBlink(resumeDelay: Duration(milliseconds: 1000)),
          ),
        );
        await _restart(tester, harness, 0);
        for (var i = 0; i < 5; i++) {
          await tester.pump(_ms * 400);
          _expectLit(harness, true, reason: '第 $i 次输入前');
          harness.probe.insertText('x');
          await tester.pump();
          _expectLit(harness, true, reason: '第 $i 次输入后');
        }
        await tester.pump(_ms * 999);
        _expectLit(harness, true, reason: '最后一次输入后 999ms');
        await tester.pump(_ms);
        _expectLit(harness, false, reason: '最后一次输入后 1000ms 熄灭');
        await tester.pump(_ms * 500);
        _expectLit(harness, true, reason: '再过 off 时长重新亮起');

        await tester.pump(_ms * 900);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump(_ms * 999);
        _expectLit(harness, true, reason: '方向键后 999ms');
        await tester.pump(_ms);
        _expectLit(harness, false, reason: '方向键后 1000ms');

        // 熄灭阶段在光标处按下指针：立即亮起并重新计时，之后照常闪烁。
        final mouse = await tester.startGesture(harness.probe.caretRectGlobal()!.center, kind: PointerDeviceKind.mouse);
        _expectLit(harness, true, reason: '按下指针立即亮起');
        await mouse.up();
        await tester.pump(_ms * 999);
        _expectLit(harness, true, reason: '指针按下后 999ms');
        await tester.pump(_ms * 1001);
        expect(harness.state.debugBlinkActive, isTrue);
      });

      testWidgets('5 ElCaretBlink.none 时始终亮、不计时', (tester) async {
        final harness = await _mount(tester, kind, caret: const ElCaretStyle(blink: ElCaretBlink.none));
        await _restart(tester, harness, 1);
        for (var i = 0; i < 20; i++) {
          await tester.pump(_ms * 250);
          _expectLit(harness, true, reason: '${(i + 1) * 250}ms');
          expect(harness.state.debugBlinkActive, isFalse);
        }
      });

      testWidgets('6 渐变：切换中途半透明，保持期间没有动画帧', (tester) async {
        final harness = await _mount(
          tester,
          kind,
          caret: const ElCaretStyle(
            color: _red,
            blink: ElCaretBlink(fadeDuration: Duration(milliseconds: 200)),
          ),
        );
        await _restart(tester, harness, 1);
        await tester.pump(_ms * 300);
        expect(tester.binding.transientCallbackCount, 0, reason: '亮起保持期');
        await tester.pump(_ms * 200);
        await tester.pump(_ms * 100);
        final opacity = harness.state.debugCaretOpacity;
        expect(opacity, inExclusiveRange(0.0, 1.0));
        expect(tester.binding.transientCallbackCount, greaterThan(0), reason: '渐变进行中');
        final painted = paintedCaret(harness.probe)!;
        expect(painted.color.a, inExclusiveRange(0.0, 1.0));
        expect(painted.color.a, closeTo(opacity, 1e-6));
        await tester.pump(_ms * 100);
        expect(harness.state.debugCaretOpacity, 0);
        await tester.pump(_ms * 100);
        expect(tester.binding.transientCallbackCount, 0, reason: '熄灭保持期');
        expectNoCaretPainted(harness.probe);
        await tester.pump(_ms * 200);
        await tester.pump(_ms * 100);
        expect(harness.state.debugCaretOpacity, inExclusiveRange(0.0, 1.0), reason: '渐亮中途');
        await tester.pump(_ms * 100);
        expect(harness.state.debugCaretOpacity, 1);
      });

      testWidgets('7 媒体设置不跳过渐变和方向键位移', (tester) async {
        final harness = await _mount(
          tester,
          kind,
          disableAnimations: true,
          caret: const ElCaretStyle(blink: ElCaretBlink(fadeDuration: Duration(milliseconds: 200))),
        );
        await _restart(tester, harness, 3);
        await tester.pump(_ms * 500);
        await tester.pump(_ms * 100);
        expect(harness.state.debugCaretOpacity, inExclusiveRange(0.0, 1.0));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        expect(harness.probe.selection.extentOffset, 2);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        await tester.pump(_ms * 80);
        expectCaretPainted(harness.probe, harness.logicalCaret);
      });

      testWidgets('8 失焦与只读：不绘制、不计时，重新聚焦立即亮起', (tester) async {
        final harness = await _mount(tester, kind);
        await _restart(tester, harness, 2);
        await tester.pump(_ms * 600);
        _expectLit(harness, false, reason: '先进入熄灭阶段');
        harness.focus.unfocus();
        await tester.pump();
        expectNoCaretPainted(harness.probe);
        expect(harness.state.debugBlinkActive, isFalse);
        await tester.pump(_ms * 2000);
        expectNoCaretPainted(harness.probe);
        harness.focus.requestFocus();
        await tester.pump();
        _expectLit(harness, true, reason: '重新聚焦后立即亮起');
        expect(harness.state.debugBlinkActive, isTrue);

        await tester.pumpWidget(_host(harness.build(const EditingStyle(), readOnly: true)));
        await tester.pump();
        harness.focus.requestFocus();
        await tester.pump();
        for (var i = 0; i < 4; i++) {
          expectNoCaretPainted(harness.probe, reason: '只读时始终不绘制');
          expect(harness.state.debugBlinkActive, isFalse);
          await tester.pump(_ms * 300);
        }
      });

      testWidgets('9 TickerMode 关闭或应用不在前台时停止计时，恢复后重新开始', (tester) async {
        final harness = await _mount(tester, kind);
        await _restart(tester, harness, 1);
        expect(harness.state.debugBlinkActive, isTrue);

        const style = EditingStyle();
        await tester.pumpWidget(_host(harness.build(style), tickerEnabled: false));
        expect(harness.state.debugBlinkActive, isFalse);
        await tester.pump(_ms * 1500);
        expect(harness.state.debugBlinkActive, isFalse);
        expect(harness.state.debugCaretOpacity, 1);
        await tester.pumpWidget(_host(harness.build(style)));
        expect(harness.state.debugBlinkActive, isTrue);

        addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        expect(harness.state.debugBlinkActive, isFalse);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        expect(harness.state.debugBlinkActive, isFalse);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        expect(harness.state.debugBlinkActive, isTrue);
        expect(harness.state.debugCaretOpacity, 1);
      });

      testWidgets('11 高度：缺省取行距，给值时居中且不超过行距，caretGeometry 始终整行', (tester) async {
        Future<_Harness> mount(ElCaretStyle caret) => _mount(
          tester,
          kind,
          style: EditingStyle(
            viewStyle: ElStyle(lineHeight: 20 / 14),
            caretStyle: caret,
          ),
        );
        var harness = await mount(const ElCaretStyle());
        await _restart(tester, harness, 1);
        final logical = harness.logicalCaret;
        expect(logical.height, closeTo(harness.state.linePitch.value, 0.01));
        expectCaretPainted(harness.probe, logical);

        await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
        harness = await mount(const ElCaretStyle(height: 10));
        await _restart(tester, harness, 1);
        final full = harness.logicalCaret;
        final painted = paintedCaret(harness.probe)!.rrect.outerRect;
        expect(painted.height, closeTo(10, 0.01));
        expect(painted.center.dy, closeTo(full.center.dy, 0.01));
        expect(painted.left, closeTo(full.left, 0.01));
        expect(harness.probe.caretGeometry.value!.height, closeTo(full.height, 0.01), reason: '逻辑矩形不变');

        await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
        harness = await mount(const ElCaretStyle(height: 1000));
        await _restart(tester, harness, 1);
        expectCaretPainted(harness.probe, harness.logicalCaret, reason: '超过行距时限制为行距');
      });

      testWidgets('12 跳动动画：时长为零直接落位，缺省 80ms，可改为 200ms', (tester) async {
        for (final (duration, halfway) in [
          (Duration.zero, Duration.zero),
          (const Duration(milliseconds: 80), const Duration(milliseconds: 40)),
          (const Duration(milliseconds: 200), const Duration(milliseconds: 100)),
        ]) {
          await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
          final harness = await _mount(
            tester,
            kind,
            caret: duration == const Duration(milliseconds: 80)
                ? const ElCaretStyle()
                : ElCaretStyle(motionDuration: duration),
          );
          await _restart(tester, harness, 5);
          await tester.pump(_ms * 100);
          final start = harness.logicalCaret;
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          final end = harness.logicalCaret;
          expect(end.left, lessThan(start.left));
          await tester.pump();
          if (duration == Duration.zero) {
            expect(tester.binding.transientCallbackCount, 0);
            expectCaretPainted(harness.probe, end, reason: '没有动画');
            continue;
          }
          await tester.pump(halfway);
          final painted = paintedCaret(harness.probe)!.rrect.outerRect;
          expect(painted.left, inExclusiveRange(end.left, start.left), reason: '$duration 的中途');
          expect(harness.state.debugBlinkActive, isFalse, reason: '跳动期间不计时');
          await tester.pump(duration);
          expectCaretPainted(harness.probe, end, reason: '$duration 结束后落在目标');
          expect(harness.state.debugBlinkActive, isTrue);
        }
      });

      testWidgets('光标移动采用编辑根声明的过渡时长与曲线', (tester) async {
        final harness = await _mount(
          tester,
          kind,
          style: const EditingStyle(
            viewStyle: ElStyle(transition: [ElTransition.all(Duration(milliseconds: 240), Curves.linear)]),
            caretStyle: ElCaretStyle(blink: ElCaretBlink.none),
          ),
        );
        await _restart(tester, harness, 5);
        Future<void> checkMove(Future<void> Function() move) async {
          final start = harness.logicalCaret;
          await move();
          final end = harness.logicalCaret;
          expect(end.left, isNot(start.left));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          expect(paintedCaret(harness.probe)!.rrect.left, closeTo((start.left + end.left) / 2, 0.01));
          await tester.pump(const Duration(milliseconds: 120));
          expectCaretPainted(harness.probe, end);
        }

        await checkMove(() async => tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft));
        await checkMove(() async => harness.state.setSelection(const TextSelection.collapsed(offset: 1)));
        await checkMove(() => tester.tapAt(harness.state.rectAtOffset(3, global: true)!.center));
      });

      for (final singleLine in kind == _Kind.input ? [true, false] : [false]) {
        for (final viaOtherInput in [false, true]) {
          testWidgets('单行=$singleLine，经${viaOtherInput ? '其它输入框' : '外部空白'}返回时首次光标直接落位', (tester) async {
            debugDefaultTargetPlatformOverride = TargetPlatform.windows;
            addTearDown(() => debugDefaultTargetPlatformOverride = null);
            final harness = _Harness(
              kind,
              singleLine ? 'alpha beta gamma delta' : 'alpha beta\ngamma delta',
              singleLine: singleLine,
            );
            final other = _Harness(_Kind.input, 'other input', singleLine: true);
            addTearDown(() async {
              await tester.pumpWidget(const ElView());
              harness.focus.dispose();
              other.focus.dispose();
            });
            const style = EditingStyle(
              viewStyle: ElStyle(transition: [ElTransition.all(Duration(milliseconds: 240), Curves.linear)]),
              caretStyle: ElCaretStyle(blink: ElCaretBlink.none),
            );
            await tester.pumpWidget(
              _host(
                ElView(
                  style: ElStyle(bgColor: const Color(0xffffffff)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ElView(style: ElStyle(width: 300, height: 120), child: harness.build(style)),
                      const ElView(style: ElStyle(height: 24)),
                      ElView(style: ElStyle(width: 300, height: 40), child: other.build(const EditingStyle())),
                    ],
                  ),
                ),
                width: 500,
                height: 260,
              ),
            );
            final oldPoint = harness.state.rectAtOffset(1, global: true)!.center;
            final targetPoint = harness.state.rectAtOffset(14, global: true)!.center;
            final targetPosition = harness.state.positionAtGlobal(targetPoint);
            await tester.tapAt(oldPoint, kind: PointerDeviceKind.mouse);
            await tester.pump(const Duration(milliseconds: 400));
            expect(harness.focus.hasFocus, isTrue);
            final previousCaret = harness.logicalCaret;

            await tester.tapAt(
              viaOtherInput ? other.state.rectAtOffset(1, global: true)!.center : const Offset(450, 240),
              kind: PointerDeviceKind.mouse,
            );
            await tester.pump(const Duration(milliseconds: 400));
            expect(harness.focus.hasFocus, isFalse);
            expect(other.focus.hasFocus, viaOtherInput);

            final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
            addTearDown(mouse.removePointer);
            await mouse.down(targetPoint);
            await tester.pump();
            expect(harness.focus.hasFocus, isTrue, reason: '返回时仍在按下阶段获焦');
            expect(harness.probe.selection.extent, targetPosition);
            final targetCaret = harness.logicalCaret;
            expect(targetCaret, isNot(previousCaret), reason: '这次点击确实改变光标位置');
            // 检查实际绘制的首帧和动画中点，不能只等到动画结束后检查最终位置。
            expectCaretPainted(harness.probe, targetCaret, reason: '首次获焦直接画在本次点击处');
            await tester.pump(const Duration(milliseconds: 120));
            expectCaretPainted(harness.probe, targetCaret, reason: '首次获焦不从隐藏的旧位置补播动画');
            await mouse.up();
            await tester.pump(const Duration(milliseconds: 400));

            // 持续持焦后的鼠标重定位仍沿用声明的动画，不能全局关闭光标过渡。
            await mouse.down(oldPoint);
            await tester.pump();
            final nextCaret = harness.logicalCaret;
            expectCaretPainted(harness.probe, targetCaret);
            await tester.pump(const Duration(milliseconds: 120));
            expectCaretPainted(harness.probe, Rect.lerp(targetCaret, nextCaret, 0.5)!);
            await tester.pump(const Duration(milliseconds: 120));
            expectCaretPainted(harness.probe, nextCaret);
            await mouse.up();
          });
        }
      }

      testWidgets('13 hidden：不绘制、不计时，宽度照常预留，句柄色仍取 selectionHandleColor ?? color', (tester) async {
        final harness = await _mount(tester, kind, caret: ElCaretStyle.hidden.copyWith(width: 4, color: _red));
        await _restart(tester, harness, 1);
        for (var i = 0; i < 3; i++) {
          expectNoCaretPainted(harness.probe);
          expect(harness.state.debugBlinkActive, isFalse);
          await tester.pump(_ms * 400);
        }
        final line = harness.line(tester);
        expect(line.naturalWidth, line.lineLayout.painter.maxIntrinsicWidth.ceilToDouble() + 4);
        expect(harness.probe.caretGeometry.value!.width, closeTo(4, 0.01));
        await tester.pump();
        expect(_handleColor(tester), _red);

        await tester.pumpWidget(
          _host(
            harness.build(
              EditingStyle(caretStyle: ElCaretStyle.hidden.copyWith(color: _red)),
              selectionHandleColor: _blue,
            ),
          ),
        );
        await tester.pump();
        expect(_handleColor(tester), _blue);

        await tester.pumpWidget(_host(harness.build(const EditingStyle(caretStyle: ElCaretStyle.hidden))));
        await tester.pump();
        await tester.pump();
        expect(_handleColor(tester), _black, reason: '未声明颜色时跟随文字色');
        expect(line.scope.config.caretWidth, 1.5);
      });

      testWidgets('14 相等性：值相等的新实例不重排也不重绘，只改 radius 只重绘叠层', (tester) async {
        EditingStyle style({double radius = 0}) => EditingStyle(
          caretStyle: ElCaretStyle(color: Color(_red.toARGB32()), width: 2, radius: radius),
        );
        final harness = _Harness(kind, 'abcdef');
        addTearDown(() async {
          await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
          harness.focus.dispose();
        });
        await tester.pumpWidget(_host(harness.build(style())));
        harness.focus.requestFocus();
        await tester.pump();
        await _restart(tester, harness, 2);
        final line = harness.line(tester);
        final layer = caretLayer(harness.probe);
        final revision = line.scope.layoutRevision;

        await tester.pumpWidget(_host(harness.build(style())), phase: EnginePhase.layout);
        expect(line.scope.layoutRevision, revision);
        expect(layer.debugNeedsPaint, isFalse, reason: '值相等不重绘叠层');
        expect(line.debugNeedsPaint, isFalse, reason: '值相等不重绘正文行');
        await tester.pump();

        await tester.pumpWidget(_host(harness.build(style(radius: 1))), phase: EnginePhase.layout);
        expect(line.scope.layoutRevision, revision, reason: '只改 radius 不重新排版');
        expect(layer.debugNeedsPaint, isTrue, reason: '只改 radius 重绘叠层');
        expect(line.debugNeedsPaint, isFalse);
        await tester.pump();
        expect(paintedCaret(harness.probe)!.rrect.tlRadiusX, 1);
      });
    });
  }

  testWidgets('11b BehaviorInput 单行定高：行盒撑满，光标取基准高度贴合基线，height 在光标带内居中', (tester) async {
    for (final (height, expected) in [(null, 20.0), (10.0, 10.0), (1000.0, 20.0)]) {
      await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
      final harness = _Harness(_Kind.input, 'abc');
      addTearDown(harness.focus.dispose);
      await tester.pumpWidget(
        _host(
          harness.probe.editableText(
            focusNode: harness.focus,
            maxLine: 1,
            style: EditingStyle(
              viewStyle: ElStyle(padding: EdgeInsets.symmetric(vertical: 6), lineHeight: 20 / 14),
              caretStyle: ElCaretStyle(height: height),
            ),
          ),
          height: 40,
        ),
      );
      harness.focus.requestFocus();
      await tester.pump();
      await _restart(tester, harness, 1);
      expect(harness.state.linePitch.value, closeTo(28, 1e-3), reason: '行盒 = 40 − 6 − 6');
      final logical = harness.logicalCaret;
      expect(logical.height, closeTo(20, 1e-3), reason: '逻辑光标取基准行距');
      final painted = paintedCaret(harness.probe)!.rrect.outerRect;
      expect(painted.height, closeTo(expected, 1e-3), reason: 'height=$height');
      expect(painted.center.dy, closeTo(logical.center.dy, 1e-3));
      expect(harness.probe.caretGeometry.value!.height, closeTo(20, 1e-3));
    }
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });

  group('10 选区中的光标', () {
    testWidgets('普通 Editable 默认在键盘扩选后隐藏光标', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final probe = EditorProbe(text: 'abcdef');
      final focus = FocusNode();
      addTearDown(() async {
        await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
        focus.dispose();
      });
      await tester.pumpWidget(
        _host(
          ElEditableView(
            key: probe.key,
            focusNode: focus,
            initialText: 'abcdef',
            caretStyle: const ElCaretStyle(blink: ElCaretBlink.none),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      probe.state.setSelection(const TextSelection.collapsed(offset: 0));
      await tester.pump();
      expect(paintedCarets(probe), hasLength(1));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(probe.selection, const TextSelection(baseOffset: 0, extentOffset: 1));
      expectNoCaretPainted(probe);
    });

    for (final kind in _Kind.values) {
      testWidgets('$kind 末行形成选区后下移仍保留选区并遵守 showInSelection', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        const text = 'first\nlast line';
        final harness = await _mount(
          tester,
          kind,
          text: text,
          caret: const ElCaretStyle(blink: ElCaretBlink.none),
        );
        await _restart(tester, harness, 7);
        final origin = caretLayer(harness.probe).localToGlobal(harness.logicalCaret.center);
        final mouse = await tester.startGesture(origin, kind: PointerDeviceKind.mouse);
        await tester.pump();
        final end = harness.state.rectAtOffset(text.length, global: true)!.center;
        await mouse.moveTo(end);
        await tester.pump();
        // 先在真实行带形成选区，再移入下方空白；保留活动端，不重新出现光标。
        await mouse.moveTo(end + Offset(0, harness.logicalCaret.height * 2));
        await tester.pump();
        expect(
          harness.probe.selection,
          const TextSelection(baseOffset: 7, extentOffset: text.length),
          reason: '离开末行的真实行带后仍保留已形成的选区',
        );
        expect(harness.probe.selectedText, text.substring(7));
        void expectRangeCaret() {
          if (kind == _Kind.input) {
            expectNoCaretPainted(harness.probe);
          } else {
            expectCaretPainted(harness.probe, harness.logicalCaret);
          }
        }

        expectRangeCaret();
        await mouse.up();
        await tester.pump();
        expectRangeCaret();
      });
    }

    Future<void> extendWithShift(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
    }

    for (final (kind, caret, shown) in [
      (_Kind.input, const ElCaretStyle(), false),
      (_Kind.editor, const ElCaretStyle(), true),
      (_Kind.input, const ElCaretStyle(showInSelection: true), true),
      (_Kind.editor, const ElCaretStyle(showInSelection: false), false),
    ]) {
      testWidgets('Windows $kind showInSelection=${caret.showInSelection}：Shift+→ 扩选与鼠标拖选 ${shown ? '显示' : '不显示'}', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final harness = await _mount(tester, kind, text: 'alpha beta gamma', caret: caret);
        await _restart(tester, harness, 1);
        await extendWithShift(tester);
        expect(harness.probe.selection, const TextSelection(baseOffset: 1, extentOffset: 3));
        void expectRangeCaret(String phase) {
          if (shown) {
            expectCaretPainted(harness.probe, harness.logicalCaret, reason: phase);
            expect(harness.state.debugBlinkActive, isTrue, reason: phase);
          } else {
            expectNoCaretPainted(harness.probe, reason: phase);
            expect(harness.state.debugBlinkActive, isFalse, reason: '$phase：不显示时不计时');
          }
        }

        expectRangeCaret('键盘扩选');
        await tester.pump(_ms * 300);
        expectRangeCaret('键盘扩选 300ms 后');

        final line = harness.line(tester);
        Offset at(int offset) =>
            line.localToGlobal(line.lineLayout.caretRect(offset, TextAffinity.downstream, 0).center);
        final mouse = await tester.startGesture(at(2), kind: PointerDeviceKind.mouse);
        await tester.pump();
        await mouse.moveTo(at(9));
        await tester.pump();
        expect(harness.probe.selection.isCollapsed, isFalse);
        expect(harness.probe.selection.extentOffset, 9);
        if (shown) {
          expectCaretPainted(harness.probe, harness.logicalCaret, reason: '鼠标拖选中');
        } else {
          expectNoCaretPainted(harness.probe, reason: '鼠标拖选中');
          expect(harness.state.debugBlinkActive, isFalse);
        }
        await mouse.up();
        await tester.pump();
        expectRangeCaret('鼠标松开后');
      });
    }

    testWidgets('CoreEditor 选区活动端跟随折行处的 affinity', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final harness = await _mount(tester, _Kind.editor, text: 'abcdefghijklmnopqrstuvwx', width: 100);
      final line = harness.line(tester);
      final boundary = line.lineLayout.visualLineAt(const TextPosition(offset: 0)).end;
      final width = line.scope.config.caretWidth;
      final endOfRow = line.lineLayout.caretRect(boundary, TextAffinity.upstream, width);
      final startOfRow = line.lineLayout.caretRect(boundary, TextAffinity.downstream, width);
      expect(endOfRow.top, lessThan(startOfRow.top));
      final mouse = await tester.startGesture(
        line.localToGlobal(line.lineLayout.caretRect(0, TextAffinity.downstream, 0).center),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(line.localToGlobal(Offset(endOfRow.left, endOfRow.center.dy)));
      await tester.pump();
      expectCaretPainted(harness.probe, rectInCaretLayer(harness.probe, line, endOfRow));
      await mouse.moveTo(line.localToGlobal(Offset(startOfRow.left, startOfRow.center.dy)));
      await tester.pump();
      expectCaretPainted(harness.probe, rectInCaretLayer(harness.probe, line, startOfRow));
      await mouse.up();
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final kind in _Kind.values) {
        testWidgets('$platform $kind 触摸选区与键盘扩选一律不显示、不计时', (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final harness = await _mount(
            tester,
            kind,
            text: 'alpha beta gamma',
            caret: const ElCaretStyle(showInSelection: true),
          );
          final line = harness.line(tester);
          Offset at(int offset) =>
              line.localToGlobal(line.lineLayout.caretRect(offset, TextAffinity.downstream, 0).center);
          final touch = await tester.startGesture(at(2));
          await tester.pump(_ms * 650);
          await touch.moveTo(at(8));
          await tester.pump();
          expect(harness.probe.selection.isCollapsed, isFalse);
          expectNoCaretPainted(harness.probe);
          expect(harness.state.debugBlinkActive, isFalse);
          await touch.up();
          await tester.pump(_ms * 350);
          expectNoCaretPainted(harness.probe);
          expect(harness.state.debugBlinkActive, isFalse);

          await _restart(tester, harness, 1);
          await extendWithShift(tester);
          expect(harness.probe.selection.isCollapsed, isFalse);
          expectNoCaretPainted(harness.probe);
          expect(harness.state.debugBlinkActive, isFalse);
        });
      }
    }
  });

  group('15 组件输入框光标配置', () {
    Widget host(Widget child) => ElTestApp(
      home: ElView(
        style: ElStyle(alignment: Alignment.topLeft),
        child: ElView(style: ElStyle(width: 320), child: child),
      ),
    );

    testWidgets('组件层 BehaviorInput 将光标样式传入编辑区', (tester) async {
      await tester.pumpWidget(
        host(
          ElEditableView(
            initialText: '光标',
            caretStyle: const ElCaretStyle(color: _red, width: 4),
          ),
        ),
      );
      await tester.pump();
      final config = tester.renderObject<RenderEditableLine>(find.byType(EditableLine)).scope.config;
      expect(config.caretColor, _red);
      expect(config.caretWidth, 4);
    });
  });
}
