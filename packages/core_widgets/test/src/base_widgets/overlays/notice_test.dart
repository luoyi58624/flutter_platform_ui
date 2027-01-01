import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show Align;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  const home = SizedBox.expand(key: ValueKey('home'));

  Future<BuildContext> mount(
    WidgetTester tester, {
    VoidCallback? onTap,
    FocusNode? focusNode,
    bool bare = false,
  }) async {
    final host = ElTestApp(
      home: Directionality(
        textDirection: .rtl,
        child: Div(
          style: const .new(vars: {#answer: 42}),
          event: .new(onTap: (_) => onTap?.call()),
          child: Focus(focusNode: focusNode, autofocus: true, child: home),
        ),
      ),
    );
    await tester.pumpWidget(bare ? host : App(child: host));
    return tester.element(find.byWidget(home));
  }

  Widget panel(BuildContext context, NoticeController notice) => OverlayTransition(
    duration: Duration(milliseconds: 50),
    builder: (context, animation) => flutter.Align(
      child: FadeTransition(
        opacity: animation,
        child: Div(
          key: ValueKey(notice.group),
          style: Style(width: 100, height: 80, bgColor: Color(0xffffffff)),
        ),
      ),
    ),
  );

  testWidgets('插入后首帧前 Overlay 被销毁，所有等待都结束，替换不会挂载旧内容', (tester) async {
    final context = await mount(tester);
    var builds = 0;
    final notices = List.generate(
      16,
      (_) => Notice.show(
        context,
        builder: (context, notice) {
          builds++;
          return panel(context, notice);
        },
      ),
    );
    expect(notices.take(15).every((notice) => notice.isClosed), isTrue);
    expect(notices.last.isClosed, isFalse);
    var finished = 0;
    for (final notice in notices) {
      notice.closed.then((_) => finished++);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(builds, 0);
    expect(finished, notices.length);
    expect(notices.last.close(), same(notices.last.closed));
    expect(tester.takeException(), isNull);
  });

  testWidgets('插入当帧被不透明层盖住的通知也不在返回后重新出现', (tester) async {
    final context = await mount(tester);
    final notice = Notice.show(context, builder: panel, duration: Duration.zero);
    final cover = OverlayEntry(opaque: true, builder: (_) => const SizedBox.expand());
    notice.overlay.insert(cover);
    await tester.pump();
    await tester.pump();
    expect(notice.isClosed, isTrue);
    cover.remove();
    cover.dispose();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<Object>(Notice)), findsNothing);
  });

  testWidgets('页面 dispose 主动关闭仍在显示的通知，不在锁树时更新浮层', (tester) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    late NoticeController notice;
    await tester.pumpWidget(
      ElTestApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (_, show, _) => show ? _Owner(onDispose: () => notice.close(), child: home) : const SizedBox(),
        ),
      ),
    );
    notice = Notice.show(tester.element(find.byWidget(home)), duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    visible.value = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(notice.isClosing, isTrue);
    await tester.pumpAndSettle();
    expect(notice.isClosed, isTrue);
  });

  testWidgets('退场中的操作退出焦点与语义，不能用键盘再次提交', (tester) async {
    final context = await mount(tester);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var taps = 0;
    final notice = Notice.show(
      context,
      duration: Duration.zero,
      builder: (_, _) => OverlayTransition(
        duration: const Duration(milliseconds: 300),
        builder: (_, animation) => Center(
          child: FadeTransition(
            opacity: animation,
            child: Button(focusNode: focus, semanticLabel: '撤销归档', onTap: (_) => taps++, child: '撤销'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(find.semantics.byPredicate((node) => node.label == '撤销归档'), findsWidgets);
    notice.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 0);
    expect(focus.hasFocus, isFalse);
    expect(focus.canRequestFocus, isFalse);
    expect(find.semantics.byPredicate((node) => node.label == '撤销归档'), findsNothing);
    expect(notice.isClosed, isFalse);
    await tester.pumpAndSettle();
    expect(notice.isClosed, isTrue);
  });

  testWidgets('保留 RTL 而不带出局部 Div，不抢焦点，面板外默认穿透，可完全忽略指针', (tester) async {
    var taps = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final context = await mount(tester, onTap: () => taps++, focusNode: focus, bare: true);
    for (final pass in [false, true]) {
      final notice = Notice.show(context, duration: Duration.zero, ignorePointer: pass, builder: panel);
      await tester.pumpAndSettle();
      final marker = find.byKey(ValueKey<Object>(Notice));
      expect(focus.hasPrimaryFocus, isTrue);
      final child = tester.element(marker);
      expect(Div.of(context).getVar<int>(#answer), 42);
      expect(Div.maybeOf(child), isNull);
      expect(Directionality.of(child), TextDirection.rtl);
      await tester.tapAt(Offset(10, 10));
      expect(taps, pass ? 2 : 1);
      await tester.tapAt(tester.getCenter(marker));
      expect(taps, pass ? 3 : 1);
      final closing = notice.close();
      expect(notice.close(), same(closing));
      await tester.pumpAndSettle();
      await closing;
      expect(notice.isClosed, isTrue);
    }
  });

  testWidgets('计时从挂载开始，等待完整退场才完成 closed；零时长不自动关闭', (tester) async {
    final context = await mount(tester);
    final notice = Notice.show(context, duration: Duration(milliseconds: 100), builder: panel);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 99));
    expect(notice.isClosing, isFalse);
    await tester.pump(Duration(milliseconds: 1));
    expect(notice.isClosing, isTrue);
    expect(notice.isClosed, isFalse);
    await tester.pumpAndSettle();
    await notice.closed;
    expect(find.byKey(ValueKey<Object>(Notice)), findsNothing);
    final indefinite = Notice.show(context, duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    await tester.pump(Duration(days: 1));
    expect(indefinite.isClosed, isFalse);
    final closing = indefinite.close();
    await tester.pumpAndSettle();
    await closing;
  });

  testWidgets('只替换同分组，批量关闭尊重分组，挂载前关闭及重复关闭安全', (tester) async {
    final context = await mount(tester);
    final neverMounted = Notice.show(context, duration: Duration.zero, builder: panel);
    await neverMounted.close();
    final first = Notice.show(context, group: #a, duration: Duration.zero, builder: panel);
    final other = Notice.show(context, group: #b, duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    final next = Notice.show(context, group: #a, duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    expect(first.isClosed, isTrue);
    expect(other.isClosed, isFalse);
    expect(next.isClosed, isFalse);
    final a = Notice.closeAll(context, group: #a);
    await tester.pumpAndSettle();
    await a;
    expect(next.isClosed, isTrue);
    expect(other.isClosed, isFalse);
    final all = Notice.closeAll(context);
    await tester.pumpAndSettle();
    await all;
    expect(other.isClosed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同帧多条底部通知只发布最终占用高度，最高项移除后回落并归零', (tester) async {
    final context = await mount(tester);
    final delta = ValueNotifier(0.0);
    addTearDown(delta.dispose);
    NoticeController show(bool first) => Notice.show(
      context,
      duration: .zero,
      replacePrevious: false,
      builder: (_, notice) => ValueListenableBuilder(
        valueListenable: delta,
        builder: (_, value, _) => notice.bottom(child: SizedBox(height: first ? 40.0 + value : 80.0 - value)),
      ),
    );
    final first = show(true);
    final second = show(false);
    final height = Notice.bottomHeightOf(first.overlay);
    final changes = <double>[];
    height.addListener(() => changes.add(height.value));
    await tester.pump();
    expect(changes, [80]);
    delta.value = 30;
    await tester.pump();
    expect(changes, [80, 70]);
    first.close();
    await tester.pumpAndSettle();
    second.close();
    await tester.pumpAndSettle();
    expect(changes, [80, 70, 50, 0]);
  });

  testWidgets('穿透通知仍可播报，但不向读屏提供点击动作', (tester) async {
    final context = await mount(tester);
    for (final pass in [false, true]) {
      final notice = Notice.show(
        context,
        duration: .zero,
        ignorePointer: pass,
        builder: (_, _) => Center(
          child: Button(semanticLabel: '查看详情', onTap: (_) {}, child: '查看'),
        ),
      );
      await tester.pumpAndSettle();
      final surface = find.descendant(
        of: find.byType(Button),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
      );
      final data = tester.getSemantics(surface).getSemanticsData();
      expect(data.label, '查看详情');
      expect(data.hasAction(.tap), !pass);
      notice.close();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('销毁整个 Overlay 自动取消长计时和动画，释放关闭等待', (tester) async {
    for (final exiting in [true, false]) {
      final context = await mount(tester);
      final notice = Notice.show(context, duration: Duration(days: 1), builder: panel);
      await tester.pump();
      final closing = exiting ? notice.close() : notice.closed;
      await tester.pumpWidget(SizedBox());
      await tester.pump();
      await closing;
      expect(notice.isClosed, isTrue);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('退场中的旧通知立即暂停操作，不重复触发业务回调', (tester) async {
    final context = await mount(tester);
    var taps = 0;
    final notice = Notice.show(
      context,
      duration: Duration.zero,
      builder: (_, _) => OverlayTransition(
        duration: Duration(milliseconds: 100),
        builder: (_, animation) => Center(
          child: FadeTransition(
            opacity: animation,
            child: Button(style: Style(width: 100, height: 100), onTap: (_) => taps++, child: '操作'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(Button);
    await tester.tap(button);
    expect(taps, 1);
    final closing = notice.close();
    await tester.pump();
    await tester.tapAt(tester.getCenter(button));
    expect(taps, 1);
    await tester.pumpAndSettle();
    await closing;
  });
}

/// 模拟业务页在路由/面板移除时释放自己持有的通知。
class _Owner extends StatefulWidget {
  const _Owner({required this.onDispose, required this.child});

  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }
}
