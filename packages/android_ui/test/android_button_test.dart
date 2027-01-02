import 'dart:ui' as ui;

import 'package:android_ui/src/core.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

Widget _host(Widget child, {bool reduced = false, AndroidVersion version = .m2}) {
  Components.instance = AndroidComponents(version: version);
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Directionality(
      textDirection: .ltr,
      child: App(child: Center(child: child)),
    ),
  );
}

Finder get _button => find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
Finder get _waves => find.byWidgetPredicate(
  (widget) => widget is Div && widget.style?.bgColor != null && (widget.style?.animation?.isNotEmpty ?? false),
);

const _style = Style(width: 120, height: 64, padding: EdgeInsets.all(20), bgColor: Color(0xffffffff));
const _buttonKey = ValueKey('ripple-target');

void main() {
  testWidgets('Button.raw 在 M2 和 M3 下直接使用声明的内容与按压样式，不叠加波纹', (tester) async {
    const pressed = Color(0xff234567);
    const style = Style(width: 36, height: 28, onTap: .new(bgColor: pressed));
    var taps = 0;
    for (final version in AndroidVersion.values) {
      await tester.pumpWidget(
        _host(
          Button.raw(style: style, child: '自绘', onTap: (_) => taps++),
          version: version,
        ),
      );
      final surface = tester.widget<Div>(_button);
      expect(surface.style, same(style));
      expect(surface.child, '自绘');
      expect(tester.getSize(_button), const Size(36, 28));
      final press = await tester.startGesture(tester.getCenter(_button));
      await tester.pump();
      expect(tester.renderObject<RenderDiv>(_button).committedResolvedStyle.box.bgColor, pressed);
      expect(find.descendant(of: find.byType(Button), matching: find.byType(Div)), findsOneWidget);
      await press.up();
      await tester.pump();
      expect(_waves, findsNothing);
    }
    expect(taps, AndroidVersion.values.length);
  });

  testWidgets('有 key 的视图重排后，正在播放的波纹仍属于原视图', (tester) async {
    const a = ValueKey('a'), b = ValueKey('b');
    Widget item(Key key) => Div(
      key: key,
      style: _style,
      event: Event(onTap: (_) {}),
      child: '视图',
    ).withRipple();
    Widget tree(bool reverse) =>
        _host(Row(mainAxisSize: .min, children: reverse ? [item(b), item(a)] : [item(a), item(b)]));
    await tester.pumpWidget(tree(false));
    await tester.tap(find.byKey(a));
    await tester.pump();
    expect(_waves, findsOneWidget);
    await tester.pumpWidget(tree(true));
    expect(tester.getCenter(_waves), tester.getCenter(find.byKey(a)));
    await tester.pumpAndSettle();
  });

  testWidgets('波纹默认硬裁剪，支持自定义裁剪并保留宿主样式优先级', (tester) async {
    const view = Div(key: _buttonKey, style: _style, child: '波纹');
    Future<void> check(Div target, Clip? requested, Clip expected) async {
      await tester.pumpWidget(
        _host(requested == null ? target.withRipple() : target.withRipple(clipBehavior: requested)),
      );
      expect(tester.widget(find.byKey(_buttonKey)), same(target));
      final press = await tester.startGesture(tester.getCenter(find.byKey(_buttonKey)));
      await tester.pump();
      final clip = find.ancestor(
        of: _waves,
        matching: find.byWidgetPredicate((w) => w is Div && w.style?.clipBehavior != null),
      );
      expect(tester.widget<Div>(clip).style!.clipBehavior, expected);
      await press.cancel();
      await tester.pumpAndSettle();
    }

    await check(view, null, .hardEdge);
    await check(view, .none, .none);
    final styled = Div(
      key: _buttonKey,
      style: _style.copyWith(clipBehavior: Clip.antiAlias),
      child: '波纹',
    );
    await check(styled, .none, .antiAlias);
  });

  testWidgets('普通 Div 保留 key、事件、焦点、选中与内容状态，不增加按钮语义', (tester) async {
    final key = GlobalKey();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var taps = 0, downs = 0, childBuilds = 0;
    final child = Builder(
      builder: (_) {
        childBuilds++;
        return const Div(child: '普通视图');
      },
    );
    final original = Div(
      key: key,
      focusNode: focus,
      autofocus: true,
      selected: true,
      event: Event(onTap: (_) => taps++, onTapDown: (_) => downs++),
      style: _style.copyWith(
        color: const Color(0xffff0000),
        vars: const {Tokens.currentColor: Color(0xff33aa88)},
        onTap: Style(
          color: const Color(0xff0000ff),
          border: Border.all(borderColor: const Color(0xff123456)),
        ),
      ),
      child: child,
    );
    await tester.pumpWidget(_host(original.withRipple()));
    final view = tester.widget<Div>(find.byKey(key));
    expect(view, same(original));
    expect(view.focusNode, same(focus));
    expect(view.autofocus, isTrue);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(view.selected, isTrue);
    expect(view.semantics, isNull);
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
    await tester.pump();
    expect(downs, 1);
    expect(tester.widget<Div>(_waves).style!.bgColor, const Color(0xff0000ff));
    expect(tester.renderObject<RenderDiv>(find.byKey(key)).committedResolvedStyle.box.border, isNotNull);
    final builds = childBuilds;
    await tester.pump(const Duration(milliseconds: 125));
    expect(childBuilds, builds, reason: '逐帧动画由 Div 承担，不重建内容');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  for (final version in AndroidVersion.values) {
    testWidgets('${version.name} 按钮反馈跟随文字或图标色，直接调用扩展可独立换色或关闭反馈', (tester) async {
      const ink = Color(0xff492581);
      const hover = Color(0xff155577);
      const wave = Color(0xff008855);
      const surface = Color(0xffffeeee);
      const style = Style(color: ink, bgColor: surface, vars: {Tokens.currentColor: Color(0xffcc9900)});
      final base = Div(style: style, semantics: Button.wrapSemantics(), child: '保存');
      const icon = IconButton(
        icon: SizedBox.square(dimension: 20),
        style: .new(iconColor: ink, bgColor: surface),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      final overlays = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor != null && w.style!.bgColor!.a < 1);
      final tint = ink.withValues(alpha: version == .m3 ? .08 : .04);
      final press = version == .m3 ? .10 : .25;
      for (final (button, over, pulse, opacity) in [
        (base.withRipple(), tint, ink, press),
        (const Button(style: style, child: '保存'), tint, ink, press),
        (icon, tint, ink, press),
        (
          base.withRipple(hoverColor: hover, hoverOpacity: .1, color: wave, opacity: .2),
          hover.withValues(alpha: .1),
          wave,
          .2,
        ),
        (base.withRipple(hoverOpacity: 0, opacity: 0), null, null, 0.0),
      ]) {
        await tester.pumpWidget(_host(button, version: version));
        final center = tester.getCenter(_button);
        await mouse.moveTo(center);
        await tester.pumpAndSettle();
        if (over == null) {
          expect(overlays, findsNothing);
        } else {
          expect(tester.widget<Div>(overlays).style!.bgColor, over);
        }
        await mouse.down(center);
        await tester.pump();
        if (pulse == null) {
          expect(_waves, findsNothing);
          expect(find.byType(CustomPaint), findsNothing);
        } else if (version == .m3) {
          expect(_waves, findsNothing, reason: 'M3 不应再叠画 M2 的纯色圆');
          await tester.pump(const .new(milliseconds: 450));
          final layer = tester.widget<CustomPaint>(find.byType(CustomPaint));
          // 单独采样波纹中心，不让下方的按钮文字或悬停层干扰前景色。
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder)..translate(-layer.size.width / 2, -layer.size.height / 2);
          layer.painter!.paint(canvas, layer.size);
          final picture = recorder.endRecording();
          addTearDown(picture.dispose);
          final rgba = await tester.runAsync(() async {
            final image = await picture.toImage(1, 1);
            try {
              return (await image.toByteData())!.buffer.asUint8List();
            } finally {
              image.dispose();
            }
          });
          // Android 在进度 0.4 开始淡出底色，停在 0.5 时还剩 5/6。
          final alpha = (255 * pulse.a * opacity).round() * 5 / 6;
          expect(
            rgba,
            orderedEquals([
              for (final v in [pulse.r, pulse.g, pulse.b, 1]) closeTo(v * alpha, 1),
            ]),
          );
        } else {
          final paint = tester.widget<Div>(_waves).style!;
          expect(paint.bgColor, pulse);
          expect(paint.animation!.single.keyframes[100]!.opacity, opacity);
        }
        expect(tester.renderObject<RenderDiv>(_button).committedResolvedStyle.box.bgColor, surface);
        await mouse.up();
        await mouse.moveTo(.zero);
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('自定义悬停底色不与默认悬停叠加，加高按钮也一样', (tester) async {
    const fill = Color(0xff315489);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    for (final height in [null, 52.0]) {
      await tester.pumpWidget(
        _host(
          Button(
            style: .new(
              minHeight: height,
              onHover: const .new(bgColor: fill),
            ),
            child: '保存',
          ),
        ),
      );
      await mouse.moveTo(tester.getCenter(_button));
      await tester.pumpAndSettle();
      final face = find.byWidgetPredicate((w) => w is Div && w.style?.borderRadius != null);
      expect(tester.renderObject<RenderDiv>(face).committedResolvedStyle.box.bgColor, fill);
      expect(find.byWidgetPredicate((w) => w is Div && w.style?.bgColor?.a == .04), findsNothing);
      await mouse.moveTo(.zero);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('目标取消按下或阻止冒泡时，扩展不绘制波纹', (tester) async {
    for (final stop in [false, true]) {
      final button = Button(
        style: _style,
        event: Event(onTapDown: (e) => stop ? e.stopPropagation() : e.preventDefault()),
        child: '操作',
      );
      await tester.pumpWidget(_host(button));
      final press = await tester.startGesture(tester.getCenter(_button));
      await tester.pump();
      expect(_waves, findsNothing);
      await press.cancel();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('只拦截松手时，指针和键盘的波纹都能结束，按钮各响应一次', (tester) async {
    var taps = 0;
    final button = Button(
      autofocus: true,
      style: _style,
      event: Event(onTapUp: (e) => e.stopPropagation()),
      onTap: (_) => taps++,
      child: '操作',
    );
    await tester.pumpWidget(_host(button));
    await tester.pump();
    final touch = await tester.startGesture(tester.getCenter(_button));
    await tester.pump();
    expect(_waves, findsOneWidget);
    await touch.up();
    await tester.pumpAndSettle();
    expect(_waves, findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(_waves, findsOneWidget);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(_waves, findsNothing);
    expect(taps, 2);
  });

  testWidgets('附加波纹后保留按钮布局和键盘激活，子内容的状态与读屏动作共用同一节点', (tester) async {
    var taps = 0;
    final button = Button(
      key: _buttonKey,
      style: _style,
      block: true,
      autofocus: true,
      semanticLabel: '更多',
      onTap: (_) => taps++,
      child: const Div(semantics: .new(expanded: true), child: SizedBox.square(dimension: 16)),
    );
    await tester.pumpWidget(_host(button));
    await tester.pump();
    final target = find.byKey(_buttonKey);
    expect(tester.widget(target), same(button));
    expect(tester.getSize(target), const Size(120, 64));
    expect(_button, findsOneWidget);
    final node = tester.getSemantics(_button);
    final data = node.getSemanticsData();
    expect(data.label, '更多');
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isExpanded.toBoolOrNull(), isTrue);
    expect(tester.widget<Div>(_button).selected, isFalse);
    await tester.tap(target);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    node.owner!.performAction(node.id, .tap);
    expect(taps, 3);
    await tester.pumpAndSettle();
  });

  testWidgets('波纹出现、淡出和移除时保留原实例，不重新构造基础按钮', (tester) async {
    for (final button in <Widget>[
      Button(onTap: (_) {}, child: '保存'),
      Button(style: const .new(minHeight: 48), onTap: (_) {}, child: '确认'),
      IconButton(onTap: (_) {}, icon: const SizedBox.square(dimension: 20)),
    ]) {
      await tester.pumpWidget(_host(button));
      final host = _button;
      final original = tester.widget<Div>(host);
      final press = await tester.startGesture(tester.getCenter(host));
      await tester.pump();
      expect(_waves, findsOneWidget);
      expect(tester.widget<Div>(host), same(original));
      await press.up();
      await tester.pump(const .new(milliseconds: 280));
      expect(tester.widget<Div>(host), same(original));
      await tester.pumpAndSettle();
      expect(_waves, findsNothing);
      expect(tester.widget<Div>(host), same(original));
    }
  });

  testWidgets('直接组合 Button，沿用事件优先级、键盘激活和读屏语义', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      _host(
        Button(
          autofocus: true,
          event: Event(onTap: (_) => calls.add('event')),
          onTap: (_) => calls.add('tap'),
          semanticLabel: '保存',
          child: '保存',
        ),
      ),
    );
    await tester.pump();
    await tester.tap(_button);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(calls, ['event', 'event']);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    final semantics = tester.renderObject<RenderDiv>(_button).semantics!.properties;
    expect(semantics.button, isTrue);
    expect(semantics.label, '保存');
    semantics.onTap!();
    expect(calls, List.filled(4, 'event'));
    await tester.pumpAndSettle();
  });

  testWidgets('默认尺寸、块级布局和局部样式不依赖旧预设', (tester) async {
    await tester.pumpWidget(_host(const Button(type: .primary, child: 'A')));
    final button = tester.widget<Div>(_button);
    expect(button.style!.bgColor, const Color(0xff6200ee));
    expect(button.style!.boxShadow, AndroidShadow.button);
    expect(tester.getSize(_button), const Size(64, 36));
    await tester.pumpWidget(_host(const SizedBox(width: 300, child: Button(block: true, child: 'B'))));
    expect(tester.getSize(_button), const Size(300, 44));
    await tester.pumpWidget(_host(const Button(variant: .outline, style: Style(width: 52, height: 32), child: 'C')));
    expect(tester.getSize(_button), const Size(52, 32));
    expect(tester.widget<Div>(_button).style!.border, isNotNull);
    expect(tester.widget<Div>(_button).style!.boxShadow, isEmpty);
  });

  testWidgets('明暗配色与公共按钮主题叠加，单颗按钮直接用 style 覆盖圆角', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: .new(brightness: dark ? .dark : .light),
          child: _host(
            const Div(
              style: .new(vars: {Tokens.button: ButtonThemeData(minHeight: 48, rounded: 10)}),
              child: Button(
                type: .primary,
                style: .new(borderRadius: .all(.circular(4))),
                child: '保存',
              ),
            ),
          ),
        ),
      );
      final style = tester.widget<Div>(_button).style!;
      expect(style.bgColor, dark ? AndroidColors.purple : const Color(0xff6200ee));
      expect(style.minHeight, 48);
      expect(style.borderRadius, BorderRadius.circular(4));
    }
  });

  testWidgets('加载不改变原尺寸，加载和禁用时不允许再次激活', (tester) async {
    var taps = 0;
    Widget tree({bool loading = false, bool disabled = false}) =>
        _host(Button(loading: loading, disabled: disabled, onTap: (_) => taps++, child: '正在提交内容'));
    await tester.pumpWidget(tree());
    final size = tester.getSize(_button);
    await tester.tap(_button);
    await tester.pumpWidget(tree(loading: true));
    expect(find.byType(Progress), findsOneWidget);
    expect(tester.getSize(_button), size);
    expect(_waves, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_waves, findsNothing);
    await tester.tap(_button);
    await tester.pumpWidget(tree(disabled: true));
    await tester.tap(_button);
    expect(tester.renderObject<RenderDiv>(_button).semantics!.properties.onTap, isNull);
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Material 2 按钮的点击和语义范围限于可见表面', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_host(Button(child: 'OK', onTap: (_) => calls++)));
    final target = tester.getRect(find.byType(Button));
    expect(tester.getRect(_button), target);
    final face = tester.getRect(_button);
    expect(tester.getSemantics(_button).rect.size, face.size);
    for (final dy in [-2.0, target.height + 2]) {
      await tester.tapAt(target.topCenter + Offset(0, dy));
      await tester.pumpAndSettle();
    }
    expect(calls, 0);
    await tester.tapAt(face.center);
    await tester.pumpAndSettle();
    expect(calls, 1);
    final gesture = await tester.startGesture(face.topCenter + const Offset(0, 2));
    await gesture.moveTo(face.topCenter - const Offset(0, 3));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('所有按钮变体均保留波纹', (tester) async {
    for (final variant in ComponentVariant.values) {
      for (final reduced in [false, true]) {
        await tester.pumpWidget(
          _host(
            Button(variant: variant, child: 'OK'),
            reduced: reduced,
          ),
        );
        final gesture = await tester.startGesture(tester.getCenter(_button));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(_waves, findsOneWidget);
        await gesture.up();
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('长标签在父级限定的宽度内保持有界', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(width: 320, child: Button(block: true, child: 'Save changes and continue to the next step')),
      ),
    );
    expect(tester.getSize(_button).width, 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('加载环只提升不足 3:1 的默认颜色，禁用文字和显式图标色不受影响', (tester) async {
    Future<Color> spinner(Brightness mode, {Style? style, ComponentVariant variant = .base}) async {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: .new(brightness: mode),
          child: _host(
            Card(
              child: Button(type: .primary, variant: variant, loading: true, style: style, child: 'Loading'),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final progress = find.byType(Progress);
      final canvas = find.descendant(of: progress, matching: find.byType(CustomPaint));
      expect(tester.getSize(canvas), const Size.square(23));
      final ring = tester.widget<Progress>(progress).color!;
      if (style == null) {
        final disabled = tester.widget<Div>(_button).style!.onDisabled!;
        final original = mode == .light ? const Color(0xffa6a6a6) : const Color(0xff8a8a8a);
        final expected = variant == .text ? original.withValues(alpha: .5) : original;
        expect(disabled.color, expected);
        expect(disabled.iconColor, expected);
        final bg = Color.alphaBlend(disabled.bgColor!, Div.of(tester.element(_button)).currentBgColor);
        double ratio(Color ink) {
          final a = Color.alphaBlend(ink, bg).computeLuminance() + .05;
          final b = bg.computeLuminance() + .05;
          return a < b ? b / a : a / b;
        }

        expect(ratio(ring), greaterThanOrEqualTo(3));
        if (ratio(expected) >= 3) expect(ring, expected);
      }
      return ring;
    }

    for (final mode in Brightness.values) {
      for (final variant in ComponentVariant.values) {
        await spinner(mode, variant: variant);
      }
    }
    const custom = Color(0xff123456);
    expect(await spinner(.light, style: const Style(iconColor: custom)), custom);
    expect(
      await spinner(
        .dark,
        style: const Style(
          iconColor: Color(0xff654321),
          onDisabled: Style(iconColor: custom),
        ),
      ),
      custom,
    );
  });

  testWidgets('纯图标、整行和空内容按钮加载时圆环都位于按钮中心', (tester) async {
    for (final button in const [
      Button(loading: true, child: IconData(0xe001)),
      Button(block: true, loading: true, child: 'Send'),
      Button(loading: true),
    ]) {
      await tester.pumpWidget(_host(button));
      await tester.pump(const Duration(milliseconds: 300));
      final progress = find.byType(Progress);
      expect(tester.getCenter(progress), tester.getCenter(_button));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('同一按钮双指交叠按压，各自释放或取消后不残留波纹', (tester) async {
    await tester.pumpWidget(_host(Button(onTap: (_) {}, child: '点击')));
    final center = tester.getCenter(_button);
    final first = await tester.startGesture(center, pointer: 1);
    final second = await tester.startGesture(center + const Offset(10, 0), pointer: 2);
    await tester.pump();
    expect(_waves, findsNWidgets(2));
    await second.cancel();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_waves, findsOneWidget);
    await first.up();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_waves, findsNothing);
  });
}
