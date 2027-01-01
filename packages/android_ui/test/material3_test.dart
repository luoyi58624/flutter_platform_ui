import 'package:android_ui/src/components/data/menu_item/index.dart' show AndroidMenuInk;
import 'package:android_ui/src/components/data/menu/index.dart' show AndroidMenuState;
import 'package:android_ui/android_ui.dart';
import 'package:core_widgets/base_widgets.dart' as base;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/calendar.dart';
import 'support/host.dart';

void main() {
  const m3 = AndroidComponents(version: .m3);
  Widget scene(Widget child, {Brightness brightness = .light, TextDirection direction = .ltr, Style? style}) =>
      AndroidTestHost.build(child, components: m3, brightness: brightness, direction: direction, style: style);
  Finder button(String text) => find.byWidgetPredicate((w) => w is Button && w.child == text);

  testWidgets('M3 的主题色、色调按钮、描边和禁用态分别跟随亮暗方案和局部覆盖', (tester) async {
    const buttons = Column(
      mainAxisSize: .min,
      children: [
        Button(child: '浮起'),
        Button(type: .primary, child: '提交'),
        Button(variant: .flat, child: '次要'),
        Button(variant: .outline, child: '稍后'),
        Button(variant: .text, disabled: true, child: '不可用'),
        Button(
          style: .new(bgColor: .new(0xff17364a), borderRadius: .all(.circular(5))),
          child: '定制',
        ),
      ],
    );
    for (final dark in [false, true]) {
      await tester.pumpWidget(scene(buttons, brightness: dark ? .dark : .light));
      await tester.pumpAndSettle();
      final hosts = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
      expect(hosts, findsNWidgets(6));
      final styles = tester.widgetList<Div>(hosts).map((button) => button.style!).toList();
      expect(styles[0].boxShadow, isNotEmpty);
      expect(styles[0].bgColor, Color(dark ? 0xff1d1b20 : 0xfff7f2fa));
      expect(styles[1].bgColor, Color(dark ? 0xffd0bcff : 0xff6750a4));
      expect(styles[1].color, Color(dark ? 0xff381e72 : 0xffffffff));
      expect(styles[2].bgColor, Color(dark ? 0xff4a4458 : 0xffe8def8));
      expect(styles[3].border, isNotNull);
      expect(styles[3].bgColor!.a, 0);
      expect(styles[4].onDisabled!.color!.a, closeTo(.38, .01));
      expect(styles[5].color, const Color(0xffffffff));
      expect(styles[5].borderRadius, BorderRadius.circular(5));
    }
    await tester.pumpWidget(
      scene(
        buttons,
        style: const .new(
          vars: {Tokens.button: ButtonThemeData(minHeight: 46, rounded: 14), ThemeType.primary: Color(0xffffeb3b)},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final primary = tester.widget<Div>(
      find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true).at(1),
    );
    expect(primary.style!.color, const Color(0xff000000));
    expect(primary.style!.borderRadius, BorderRadius.circular(14));
    expect(tester.getSize(find.byType(Button).at(1)).height, 46);
  });

  testWidgets('M3 顶栏和导航栏采用 64 / 80，胶囊跟随选中项，禁用不响应', (tester) async {
    var index = 0;
    await tester.pumpWidget(
      scene(
        StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: .min,
            children: [
              const AppBar.buildToolbar(title: '邮件', ignoreStatusBar: true),
              BottomTabBar(
                selectedIndex: index,
                onChanged: (next) => setState(() => index = next),
                children: const [
                  .new(icon: Icons.home, label: '主页'),
                  .new(icon: Icons.star, label: '星标'),
                  .new(icon: Icons.settings, label: '设置', enabled: false),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final top = find.byType(AppBar);
    final bottom = find.byType(BottomTabBar);
    final pill = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == const Color(0xffe8def8));
    expect(tester.getSize(top).height, 64);
    expect(tester.widget<base.AppBar>(find.byType(base.AppBar)).style!.bgColor, const Color(0xfffef7ff));
    expect(tester.getSize(bottom).height, 80);
    expect(tester.getSize(pill), const Size(64, 32));
    final center = tester.getCenter(bottom);
    expect(tester.getCenter(pill).dx, lessThan(center.dx));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(index, 1);
    expect(tester.getCenter(pill).dx, center.dx);
    await tester.tapAt(tester.getCenter(bottom) + const Offset(244, 0));
    await tester.pumpAndSettle();
    expect(index, 1);
  });

  testWidgets('M3 开关使用 52 × 32 轨道，变径不改变圆心，双向拖动只在松开时提交', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    for (final rtl in [false, true]) {
      model.value = false;
      await tester.pumpWidget(scene(Switch(modelValue: model), direction: rtl ? .rtl : .ltr));
      await tester.pumpAndSettle();
      final target = find.byType(Switch);
      final thumb = find.byType(CompositedTransformTarget);
      final track = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == const Color(0xffe6e0e9));
      expect(tester.getSize(target), const Size(52, 48));
      expect(tester.getSize(track), const Size(52, 32));
      final start = tester.getCenter(thumb);
      final delta = Offset(rtl ? -20 : 20, 0);
      expect(start, tester.getCenter(target) - delta / 2);
      final dot = find.descendant(of: thumb, matching: find.byType(Div));
      expect(tester.getSize(dot), const Size.square(16));
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.getCenter(thumb), start);
      expect(tester.getSize(dot), const Size.square(28));
      await gesture.moveBy(delta * .8);
      await tester.pump();
      expect(model.value, isFalse);
      expect(tester.getCenter(thumb).dx, closeTo((start + delta * .8).dx, .1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(model.value, isTrue);
      expect(tester.getCenter(thumb), start + delta);
      expect(tester.getSize(dot), const Size.square(24));
    }
  });

  testWidgets('M3 选择器与输入框共用填充、描边和紧凑规格；选择和滑动仍交给基础控件', (tester) async {
    final checked = ValueNotifier(false);
    addTearDown(checked.dispose);
    final amount = ValueNotifier(20.0);
    addTearDown(amount.dispose);
    await tester.pumpWidget(
      scene(
        SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: .min,
            children: [
              const Input(placeholder: '填充'),
              const Input(themeData: AndroidInputThemeData(filled: false), placeholder: '描边'),
              const InputNumber(value: 1),
              const Select<int>(value: 1, options: [.new(value: 1, label: '选项')]),
              Checkbox<bool>.toggle(label: '开启', modelValue: checked),
              const Radio<bool>.toggle(label: '单选'),
              Slider<double>(modelValue: amount),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Input).first).height, 56);
    expect(tester.getSize(find.byType(Select<int>)).height, 56);
    expect(tester.getSize(find.byType(InputNumber)).height, 40);
    final fields = tester.widgetList<Div>(
      find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true),
    );
    expect(fields.first.style!.bgColor, const Color(0xffe6e0e9));
    expect(fields.elementAt(1).style!.bgColor!.a, 0);
    await tester.tap(find.byType(Checkbox<bool>));
    await tester.pumpAndSettle();
    expect(checked.value, isTrue);
    final slider = find.byType(Slider<double>);
    expect(tester.state<SliderState<double>>(slider).theme.trackHeight, 16);
    await tester.tap(slider);
    await tester.pumpAndSettle();
    expect(amount.value, closeTo(50, .01));
  });

  testWidgets('M3 主题色不盖住开关拖动过程，取消后回到自定义的关闭色', (tester) async {
    const off = Color(0xff555566);
    const on = Color(0xffddffee);
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      scene(
        Switch(
          modelValue: model,
          style: .new(
            vars: {
              Tokens.switchControl: const SwitchThemeData(
                thumbStyle: .new(
                  bgColor: off,
                  onSelected: .new(bgColor: on),
                ),
              ),
            },
          ),
        ),
      ),
    );
    final thumb = find.byType(CompositedTransformTarget);
    final dot = find.descendant(of: thumb, matching: find.byType(Div));
    Color color() => tester.widget<Div>(dot).style!.bgColor!;
    expect(color(), off);
    final start = tester.getCenter(thumb);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const .new(15, 0));
    await tester.pump();
    final progress = (tester.getCenter(thumb).dx - start.dx) / 20;
    expect(progress, closeTo(.75, .01));
    expect(color(), Color.lerp(off, on, progress));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(model.value, isFalse);
    expect(color(), off);
  });

  testWidgets('M3 工具提示用反色表面，只改主题底色时不继承同色文字', (tester) async {
    const tip = Tooltip(message: '预览', child: SizedBox.square(dimension: 48));
    Style panel() => tester.state<base.TooltipState>(find.byType(base.Tooltip)).themeData.style!;
    for (final dark in [false, true]) {
      final brightness = dark ? Brightness.dark : Brightness.light;
      await tester.pumpWidget(scene(tip, brightness: brightness));
      expect((panel().minWidth, panel().minHeight, panel().maxWidth), (40, 24, 200));
      expect(panel().bgColor, Color(dark ? 0xffe6e0e9 : 0xff322f35));
      expect(panel().color, Color(dark ? 0xff322f35 : 0xfff5eff7));
      final bg = Color(dark ? 0xff000000 : 0xffffffff);
      await tester.pumpWidget(
        scene(
          Div(
            style: .new(
              vars: {Tokens.tooltip: TooltipThemeData(style: .new(bgColor: bg))},
            ),
            child: tip,
          ),
          brightness: brightness,
        ),
      );
      expect(panel().bgColor, bg);
      expect(panel().color, Color(dark ? 0xffffffff : 0xff000000));
      expect(panel().iconColor, panel().color);
    }
  });

  testWidgets('M3 暗色下菜单、侧抽屉、底部面板和对话框使用各自的色阶，显式底色仍优先', (tester) async {
    await tester.pumpWidget(scene(const Button(child: '打开'), brightness: .dark));
    final trigger = tester.element(button('打开'));
    final menu = AndroidMenuState.styleFor(trigger, const .new()).style!;
    expect(menu.bgColor, const Color(0xff211f26));
    final selected = AndroidMenuInk.itemStyle(trigger, MenuItem(title: '相册', selected: true));
    expect(selected.bgColor, const Color(0xff4a4458));
    final components = Components.instance as AndroidComponents;
    final scrim = components.modalDefaults(trigger).modalColor;
    final drawer = components.drawerStyle(trigger, .left, null, scrim);
    expect(drawer.bgColor, const Color(0xff1d1b20));
    expect(drawer.borderRadius, const BorderRadius.horizontal(right: .circular(16)));
    final sheet = components.drawerStyle(trigger, .down, null, scrim);
    expect(sheet.bgColor, const Color(0xff211f26));
    expect(sheet.borderRadius, const BorderRadius.vertical(top: .circular(28)));
    for (final custom in [false, true]) {
      final result = AndroidDialogConfirm.show(
        trigger,
        title: '确认',
        child: '上传相册？',
        style: custom ? const .new(bgColor: .new(0xffffffff)) : null,
      );
      await tester.pumpAndSettle();
      final dialog = tester.widget<Div>(
        find.descendant(of: find.byType(base.Dialog), matching: find.byType(Div)).first,
      );
      expect(dialog.style!.bgColor, Color(custom ? 0xffffffff : 0xff2b2930));
      expect(dialog.style!.borderRadius, BorderRadius.circular(28));
      final title = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.child == '确认'));
      expect(title.style!.fontSize, 24);
      expect(title.style!.color, Color(custom ? 0xff000000 : 0xffe6e0e9));
      await tester.tap(button('确定'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    }
  });

  testWidgets('M3 日期框：40 的选中圆点、横竖屏共用同一份草稿，确认只回写一次', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(412, 820);
    addTearDown(tester.view.reset);
    final changes = <DateTime?>[];
    await tester.pumpWidget(scene(DatePicker(value: DateTime(2026, 3, 12), onChanged: changes.add)));
    await tester.tap(find.byType(DatePicker));
    await tester.pumpAndSettle();
    final dialog = tester.widget<Div>(find.descendant(of: find.byType(base.Dialog), matching: find.byType(Div)).first);
    expect(dialog.style!.bgColor, const Color(0xffece6f0));
    final day = CalendarProbe.cell('12');
    expect(tester.getSize(day), const Size.square(40));
    expect(tester.widget<Div>(day).style!.bgColor, const Color(0xff6750a4));
    await tester.tap(CalendarProbe.cell('13'));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    tester.view.physicalSize = const .new(820, 412);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(CalendarProbe.cell('13')).semantics!.properties.selected, isTrue);
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2026, 3, 13)]);
  });

  testWidgets('M3 320 宽 RTL 时间框：当前单位有独立底色，改秒后取消不写回', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 660);
    addTearDown(tester.view.reset);
    final changes = <Duration?>[];
    await tester.pumpWidget(
      scene(
        TimePicker(value: const .new(hours: 10, minutes: 35), showSeconds: true, onChanged: changes.add),
        brightness: .dark,
        direction: .rtl,
      ),
    );
    await tester.tap(find.byType(TimePicker));
    await tester.pumpAndSettle();
    Finder part(int index) => find.byKey(ValueKey('time-part-$index'));
    Color? fill(int index) => tester.widget<Div>(part(index)).style!.bgColor;
    expect(fill(0), const Color(0xff4f378b));
    expect(fill(2), const Color(0xff36343b));
    await tester.tap(part(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('time-increase')));
    await tester.pumpAndSettle();
    expect(fill(2), const Color(0xff4f378b));
    expect(fill(0), const Color(0xff36343b));
    expect(tester.widget<Div>(part(2)).semantics!.properties.value, '01');
    await tester.tap(button('CANCEL'));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
  });
}
