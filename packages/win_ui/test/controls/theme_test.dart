import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';
import 'package:win_ui/src/components/basic/icon_button/index.dart' show WinIconButtonState;

import '../support/stage.dart';

void main() {
  final buttons = find.descendant(
    of: find.byType(Button),
    matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
  );
  testWidgets('图标按钮跟随经典和 Fluent 密度，提示和焦点留在同一按钮上', (t) async {
    var calls = 0;
    final icon = IconButton(icon: const IconData(0xe001), tooltip: '固定', onTap: (_) => calls++);
    final target = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    for (final (aero, fluent) in [(false, false), (true, false), (false, true)]) {
      await t.pumpWidget(
        WinStage.build(
          Center(child: icon),
          components: .new(win7: aero),
          fluent: fluent,
        ),
      );
      await t.pumpAndSettle();
      expect(t.state(find.byWidget(icon)), isA<WinIconButtonState>());
      expect(find.byType(WinTooltip), findsOneWidget);
      expect(t.getSize(target), Size.square(fluent ? 32 : 24));
      final style = t.widget<Div>(target).style!;
      expect(style.iconSize, 16);
      expect(style.onFocusVisible!.outline!.outlineOffset, -2);
      expect(style.onTap!.boxShadow, aero ? isNotEmpty : isNull);
      await t.tap(target);
      await t.pumpAndSettle();
    }
    expect(calls, 3);
  });

  testWidgets('Windows 按钮读取局部主题，撤销后恢复当前外观，不影响同级按钮', (t) async {
    const theme = ButtonThemeData(
      minWidth: 110,
      minHeight: 38,
      blockMinHeight: 46,
      rounded: 7,
      fontSize: 16,
      fontWeight: .w600,
      iconSize: 19,
      bgColor: .new(0xff18456a),
      borderWidth: 3,
      borderColor: .new(0xff3278b9),
      padding: .symmetric(horizontal: 18, vertical: 4),
    );
    const sample = Button(child: SizedBox.square(dimension: 12));
    Widget page(ButtonThemeData? local, {bool aero = false, bool fluent = false}) => WinStage.build(
      Column(
        mainAxisSize: .min,
        children: [
          sample,
          Div(
            style: .new(vars: {Tokens.button: ?local}),
            child: const Column(
              mainAxisSize: .min,
              children: [
                sample,
                Button(block: true, child: '整行'),
                Button(style: .new(height: 28, fontSize: 12), child: '指定尺寸'),
              ],
            ),
          ),
        ],
      ),
      components: .new(win7: aero),
      fluent: fluent,
      animations: false,
    );

    for (final (aero, fluent) in [(false, false), (true, false), (false, true)]) {
      await t.pumpWidget(page(theme, aero: aero, fluent: fluent));
      final plain = t.renderObject<RenderDiv>(buttons.first);
      final local = t.renderObject<RenderDiv>(buttons.at(1));
      final style = local.committedResolvedStyle;
      expect(plain.size.height, fluent ? 32 : 24);
      expect(plain.committedResolvedStyle.box.gradient != null, aero);
      expect(local.size.width, theme.minWidth);
      expect(local.size.height, theme.minHeight);
      expect(style.box.bgColor, theme.bgColor);
      expect(t.widget<Div>(buttons.at(1)).style!.padding, theme.padding);
      expect(style.box.gradient, isNull);
      expect(style.box.borderRadius, BorderRadius.circular(7));
      expect(style.box.border!.borderTop.borderColor, theme.borderColor);
      expect(style.box.border!.borderTop.borderWidth, theme.borderWidth);
      expect(style.textStyle.fontSize, theme.fontSize);
      expect(style.textStyle.fontWeight, theme.fontWeight);
      expect(style.inheritedBox.iconSize, theme.iconSize);
      expect(style.textStyle.color, const Color(0xffffffff));
      expect(t.getSize(buttons.at(2)).height, theme.blockMinHeight);
      expect(t.getSize(buttons.last).height, 28);
      expect(t.renderObject<RenderDiv>(buttons.last).committedResolvedStyle.textStyle.fontSize, 12);

      await t.pumpWidget(page(const .new(borderWidth: 0), aero: aero, fluent: fluent));
      expect(local.committedResolvedStyle.box.border, isNull);
      await t.pumpWidget(page(null, aero: aero, fluent: fluent));
      expect(t.renderObject<RenderDiv>(buttons.at(1)), same(local));
      expect(local.size.height, plain.size.height);
      expect(local.committedResolvedStyle.box, plain.committedResolvedStyle.box);
    }
  });

  testWidgets('按钮主题不覆盖主按钮强调色和高对比度配色', (t) async {
    Widget page(bool contrast) => WinStage.build(
      MediaQuery(
        data: MediaQueryData(highContrast: contrast),
        child: const Div(
          style: .new(vars: {Tokens.button: ButtonThemeData(minHeight: 40, bgColor: .new(0xff223344), borderWidth: 0)}),
          child: Column(
            mainAxisSize: .min,
            children: [
              Button(child: '普通'),
              Button(type: .primary, child: '主按钮'),
            ],
          ),
        ),
      ),
    );
    await t.pumpWidget(page(false));
    final primary = t.renderObject<RenderDiv>(buttons.last);
    expect(primary.committedResolvedStyle.box.bgColor, const Color(0xff0078d4));
    expect(primary.size.height, 40);
    await t.pumpWidget(page(true));
    await t.pumpAndSettle();
    final regular = t.renderObject<RenderDiv>(buttons.first);
    expect(regular.committedResolvedStyle.box.bgColor, const Color(0xffffffff));
    expect(regular.committedResolvedStyle.box.border!.borderTop.borderWidth, 2);
    expect(regular.size.height, 40);
  });

  testWidgets('按钮在自定义中灰和浅色强调色上仍看得清，减少动态效果不影响局部样式', (t) async {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return x > y ? x / y : y / x;
    }

    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget page(Color accent, {bool animated = true, bool fluent = false}) => WinStage.build(
      Column(
        mainAxisSize: .min,
        children: [
          Button(focusNode: focus, type: .primary, onTap: (_) {}, child: '保存'),
          const Button(
            type: .primary,
            style: .new(bgColor: .new(0xff5837b2)),
            child: '局部',
          ),
        ],
      ),
      components: .new(accent: accent),
      animations: animated,
      fluent: fluent,
    );
    final target = buttons.first;
    const middle = Color(0xff838383);
    await t.pumpWidget(page(middle));
    final node = t.renderObject<RenderDiv>(target);
    final custom = t.renderObject<RenderDiv>(buttons.last);
    void check() {
      final style = node.committedResolvedStyle;
      expect(contrast(style.box.bgColor!, style.textStyle.color!), greaterThanOrEqualTo(4.5));
      expect(custom.committedResolvedStyle.box.bgColor, const Color(0xff5837b2));
    }

    check();
    const pale = Color(0xffffed8c);
    await t.pumpWidget(page(pale, animated: false));
    expect(node.committedResolvedStyle.box.bgColor, pale);
    check();
    await t.sendKeyEvent(.tab);
    await t.pumpAndSettle();
    final stroke = node.committedResolvedStyle.box.outline!.outlineColor!;
    expect(contrast(stroke, const Color(0xffffffff)), greaterThanOrEqualTo(3));
    final mouse = await t.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: t.getCenter(target));
    await t.pump();
    final hover = node.committedResolvedStyle.box.bgColor;
    expect(hover, isNot(pale), reason: '减少动态效果时，第一帧就应到达悬停色');
    await t.pump(const .new(milliseconds: 100));
    expect(node.committedResolvedStyle.box.bgColor, hover);
    check();
    await t.pumpWidget(page(middle, fluent: true));
    await t.pumpAndSettle();
    await mouse.down(t.getCenter(target));
    await t.pumpAndSettle();
    check();
    await mouse.up();
    await t.pumpAndSettle();
  });

  testWidgets('等值预设不重建订阅者，强调色、版本、标题栏和光标变更分别生效', (t) async {
    final reads = <WinComponents>[];
    final listener = Builder(
      builder: (context) {
        final style = Div.of(context);
        reads.add(
          WinComponents(
            win7: style.getVar<bool>(#win7)!,
            accentTitleBar: style.getVar<bool>(#accentTitleBar)!,
            accent: style.getVar<Color>(ThemeType.primary),
            caretStyle: style.getVar<CaretStyle>(CaretStyle),
          ),
        );
        return const SizedBox.shrink();
      },
    );
    Widget frame({bool aero = false, Color? accent, bool title = false, double cursor = 1}) => WinStage.build(
      listener,
      components: .new(
        win7: aero,
        accent: accent,
        accentTitleBar: title,
        caretStyle: .new(width: cursor),
      ),
    );
    await t.pumpWidget(frame());
    await t.pumpWidget(frame());
    expect(reads, hasLength(1));
    await t.pumpWidget(frame(aero: true));
    expect(reads.last.win7, isTrue);
    await t.pumpWidget(frame(aero: true, title: true));
    expect(reads.last.accentTitleBar, isTrue);
    await t.pumpWidget(frame(aero: true, title: true, cursor: 3));
    expect(reads.last.caretStyle?.width, 3);
    const purple = Color(0xff7929b1);
    await t.pumpWidget(frame(aero: true, title: true, cursor: 3, accent: purple));
    expect(reads.last.accent, purple);
    expect(reads, hasLength(5));
    expect(
      reads.last.hashCode,
      WinComponents(win7: true, accent: purple, accentTitleBar: true, caretStyle: const .new(width: 3)).hashCode,
    );
  });

  testWidgets('同一屏幕的局部强调色、模式与高对比度不串色，切换后保留按钮', (t) async {
    final accent = ValueNotifier(const Color(0xff782da8));
    addTearDown(accent.dispose);
    const sample = Button(type: .primary, child: '应用');
    Widget page(bool dark, bool contrast) => WinStage.build(
      MediaQuery(
        data: MediaQueryData(highContrast: contrast),
        child: Column(
          mainAxisSize: .min,
          children: [
            sample,
            ValueListenableBuilder(
              valueListenable: accent,
              child: sample,
              builder: (_, color, child) => Div(
                style: .new(vars: {ThemeType.primary: color}),
                child: child,
              ),
            ),
            const WinFluent(child: sample),
          ],
        ),
      ),
      dark: dark,
    );
    await t.pumpWidget(page(false, false));
    final nodes = t.renderObjectList<RenderDiv>(buttons).toList();
    List<Color?> colors() => [for (final n in nodes) n.committedResolvedStyle.box.bgColor];
    expect(colors(), [const Color(0xff0078d4), accent.value, const Color(0xff0078d4)]);
    expect(t.getSize(buttons.last).height, 32);
    for (var i = 0; i < 8; i++) {
      accent.value = Color(0xff523849 + 0x1010 * i);
      await t.pumpAndSettle();
      expect(colors()[1], accent.value);
    }
    await t.pumpWidget(page(true, true));
    await t.pumpAndSettle();
    expect(colors(), [const Color(0xff60cdff), accent.value, const Color(0xff60cdff)]);
    expect(nodes.first.committedResolvedStyle.box.border?.borderTop.borderWidth, 2);
    await t.pumpWidget(page(false, false));
    await t.pumpAndSettle();
    expect(colors().first, const Color(0xff0078d4));
    expect(nodes.first.committedResolvedStyle.box.border?.borderTop.borderWidth, 1);
  });
}
