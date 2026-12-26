import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show SingleChildScrollView;
import 'package:flutter_test/flutter_test.dart';

void main() {
  FocusNode node() {
    final node = FocusNode();
    addTearDown(node.dispose);
    return node;
  }

  Widget host(List<Widget> children) => Directionality(
    textDirection: TextDirection.ltr,
    child: Column(children: children),
  );

  Widget native(FocusNode n) => Focus(focusNode: n, child: const SizedBox(width: 40, height: 40));

  testWidgets('默认保留异步提交；显式立即提交和回到上一子节点都保留来源', (t) async {
    final a = node(), b = node();
    final reasons = <FocusReason>[];
    final events = Event(onFocus: (e) => reasons.add(e.focusReason), onBlur: (e) => reasons.add(e.focusReason));
    await t.pumpWidget(host([Div(focusNode: a, event: events), Div(focusNode: b, event: events)]));
    FocusUtil.requestFocus(a);
    expect(a.hasPrimaryFocus, isFalse);
    await t.pump();
    expect(a.hasPrimaryFocus, isTrue);
    expect(reasons, [FocusReason.programmatic]);
    reasons.clear();
    FocusUtil.requestFocus(b, reason: .keyboard, immediate: true);
    expect(b.hasPrimaryFocus, isTrue);
    expect(reasons, [FocusReason.keyboard, FocusReason.keyboard]);
    reasons.clear();
    FocusUtil.unfocus(b, reason: .lifecycle, disposition: .previouslyFocusedChild, immediate: true);
    expect(a.hasPrimaryFocus, isTrue);
    expect(reasons, [FocusReason.lifecycle, FocusReason.lifecycle]);
  });

  testWidgets('构建过程不强制提交，松开导航键后的显式键盘请求仍亮环', (t) async {
    final a = node();
    final visible = FocusVisibility(a);
    addTearDown(visible.dispose);
    await t.pumpWidget(host([native(a)]));
    await t.sendKeyDownEvent(LogicalKeyboardKey.f10);
    expect(FocusUtil.keyboardNavigationInFlight, isTrue);
    await t.sendKeyUpEvent(LogicalKeyboardKey.f10);
    expect(FocusUtil.keyboardNavigationInFlight, isFalse);
    await t.pumpWidget(
      host([
        native(a),
        Builder(
          builder: (context) {
            FocusUtil.requestFocus(a, reason: .keyboard, immediate: true);
            expect(a.hasPrimaryFocus, isFalse);
            return const SizedBox.shrink();
          },
        ),
      ]),
    );
    await t.pump();
    expect(a.hasPrimaryFocus, isTrue);
    expect(visible.value, isTrue);
  });

  testWidgets('显式程序请求优先于按下的方向键；鼠标收环不失焦，释放观察器不销毁节点', (t) async {
    final a = node(), b = node();
    final visible = FocusVisibility(a);
    final changes = <bool>[];
    visible.addListener(() => changes.add(visible.value));
    await t.pumpWidget(host([native(a), native(b)]));
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    FocusUtil.requestFocus(a, reason: .programmatic);
    await t.pump();
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    expect(a.hasPrimaryFocus, isTrue);
    expect(visible.value, isFalse);
    b.requestFocus();
    await t.pump();
    FocusUtil.requestFocus(a, reason: .keyboard);
    await t.pump();
    expect(visible.value, isTrue);
    await t.tapAt(const Offset(1, 1), kind: PointerDeviceKind.mouse);
    await t.pump();
    expect(a.hasPrimaryFocus, isTrue);
    expect(changes, [true, false]);
    visible.dispose();
    b.requestFocus();
    await t.pump();
    a.requestFocus();
    await t.pump();
    expect(a.hasPrimaryFocus, isTrue);
    expect(changes, [true, false]);
  });

  testWidgets('同一轮多次请求只认最后实际落点，原生请求覆盖后不会串来源', (t) async {
    final a = node(), b = node(), c = node();
    final reasons = <FocusReason>[];
    Widget item(FocusNode n) => Div(
      focusNode: n,
      event: Event(onFocus: (e) => reasons.add(e.focusReason), onBlur: (e) => reasons.add(e.focusReason)),
    );
    await t.pumpWidget(host([item(a), item(b), item(c)]));
    FocusUtil.requestFocus(a, reason: .keyboard);
    FocusUtil.requestFocus(b, reason: .pointer);
    await t.pump();
    expect(reasons, [FocusReason.pointer]);
    reasons.clear();
    FocusUtil.requestFocus(a, reason: .keyboard);
    c.requestFocus();
    await t.pump();
    expect(reasons, [FocusReason.programmatic, FocusReason.programmatic]);
    reasons.clear();
    a.requestFocus();
    await t.pump();
    expect(reasons, [FocusReason.programmatic, FocusReason.programmatic]);
  });

  testWidgets('原生请求覆盖失焦时不继承生命周期来源，换绑后不再恢复已摘下的节点', (t) async {
    final a = node(), b = node(), next = node();
    final reasons = <FocusReason>[];
    Widget tree(FocusNode first) => host([
      Div(
        focusNode: first,
        event: Event(onBlur: (e) => reasons.add(e.focusReason)),
      ),
      Div(
        focusNode: b,
        event: Event(onFocus: (e) => reasons.add(e.focusReason)),
      ),
    ]);
    await t.pumpWidget(tree(a));
    a.requestFocus();
    await t.pump();
    FocusUtil.unfocus(a, reason: .lifecycle);
    b.requestFocus();
    await t.pump();
    expect(reasons, [FocusReason.programmatic, FocusReason.programmatic]);
    await t.pumpWidget(tree(next));
    expect(FocusUtil.canRestoreFocus(a), isFalse);
    expect(FocusUtil.canRestoreFocus(next), isTrue);
  });

  testWidgets('失焦回调内发起的下一次换焦不覆盖正在交接的来源', (t) async {
    final a = node(), b = node(), c = node();
    final log = <String>[];
    await t.pumpWidget(
      host([
        Div(
          focusNode: a,
          event: Event(
            onBlur: (e) {
              log.add('a-:${e.focusReason.name}');
              FocusUtil.requestFocus(c, reason: .keyboard);
            },
          ),
        ),
        Div(
          focusNode: b,
          event: Event(
            onFocus: (e) => log.add('b+:${e.focusReason.name}'),
            onBlur: (e) => log.add('b-:${e.focusReason.name}'),
          ),
        ),
        Div(
          focusNode: c,
          event: Event(onFocus: (e) => log.add('c+:${e.focusReason.name}')),
        ),
      ]),
    );
    a.requestFocus();
    await t.pump();
    FocusUtil.requestFocus(b, reason: .pointer);
    await t.pump();
    expect(log, unorderedEquals(['a-:pointer', 'b+:pointer', 'b-:keyboard', 'c+:keyboard']));
    expect(c.hasPrimaryFocus, isTrue);
  });

  testWidgets('恢复检查排除未挂载、卸载、禁用及 Offstage，但允许视口外的已挂载节点', (t) async {
    final target = node(), hidden = node(), disabled = node();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    expect(FocusUtil.canRestoreFocus(target), isFalse);
    FocusUtil.ensureVisible(target);
    await t.pumpWidget(
      host([
        Offstage(child: native(hidden)),
        ExcludeFocus(child: native(disabled)),
        SizedBox(
          height: 100,
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(children: [const SizedBox(height: 400), native(target)]),
          ),
        ),
      ]),
    );
    expect(FocusUtil.canRestoreFocus(hidden), isFalse);
    expect(FocusUtil.canRestoreFocus(disabled), isFalse);
    expect(FocusUtil.canRestoreFocus(target), isTrue);
    FocusUtil.requestFocus(target);
    await t.pump();
    expect(scroll.offset, 0);
    FocusUtil.requestFocus(target, ensureVisible: true);
    await t.pump();
    expect(scroll.offset, greaterThan(0));
    await t.pumpWidget(const SizedBox.shrink());
    expect(FocusUtil.canRestoreFocus(target), isFalse);
  });
}
