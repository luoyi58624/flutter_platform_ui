import 'package:core_widgets/base_widgets.dart' show Divider, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  Widget host(Widget child, {TextDirection direction = .ltr, bool reduce = false}) {
    Components.instance = const IosComponents(version: .ios26);
    return MediaQuery(
      data: .new(disableAnimations: reduce),
      child: Directionality(
        textDirection: direction,
        child: App(
          child: Center(child: SizedBox(width: 320, child: child)),
        ),
      ),
    );
  }

  testWidgets('标题和控制器可中断折叠，保活的内容不接受焦点；更换控制器时解绑', (tester) async {
    final control = IosExpansionTileController();
    final other = IosExpansionTileController(initiallyExpanded: true);
    final node = FocusNode();
    addTearDown(control.dispose);
    addTearDown(other.dispose);
    addTearDown(node.dispose);
    final calls = <bool>[];
    Widget item(IosExpansionTileController controller) => host(
      IosExpansionTile(
        title: 'Inbox',
        controller: controller,
        onExpansionChanged: calls.add,
        maintainState: true,
        children: [
          Focus(
            focusNode: node,
            child: const Div(child: 'Inner'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(item(control));
    expect(label('Inner'), findsNothing);
    expect(node.canRequestFocus, isFalse);
    await tester.tap(label('Inbox'));
    await tester.pumpAndSettle();
    expect(node.canRequestFocus, isTrue);
    final element = tester.element(label('Inner'));
    control.collapse();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    expect(node.canRequestFocus, isFalse);
    control.expand();
    await tester.pumpAndSettle();
    expect(tester.element(label('Inner')), same(element));
    await tester.tap(label('Inbox'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(item(other));
    control.toggle();
    control.collapse();
    await tester.pumpAndSettle();
    expect(calls, [true, false, true, false]);
    expect(tester.element(label('Inner')), same(element));
  });

  testWidgets('默认折叠不构建内容，关闭动画时同步切换，禁用行不可点', (tester) async {
    Widget item(bool disabled) => host(
      IosExpansionTile(
        title: 'Drafts',
        disabled: disabled,
        children: const [Div(child: 'Message')],
      ),
      reduce: true,
    );
    final content = find.byWidgetPredicate((w) => w is Div && w.child == 'Message', skipOffstage: false);
    await tester.pumpWidget(item(true));
    await tester.tapAt(tester.getCenter(label('Drafts')));
    await tester.pump();
    expect(content, findsNothing);
    await tester.pumpWidget(item(false));
    await tester.tap(label('Drafts'));
    await tester.pump();
    expect(content, findsOneWidget);
    await tester.tap(label('Drafts'));
    await tester.pump();
    expect(content, findsNothing);
  });

  testWidgets('分组卡面读取页面背景色而非全局颜色，向内层提供实际表面色', (tester) async {
    const grouped = Color(0xfff2f2f7);
    Color? surface;
    Components.instance = const IosComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: IosApp(
          home: IosPageScaffold(
            backgroundColor: grouped,
            child: IosListSection.insetGrouped(
              children: [
                Builder(
                  builder: (context) {
                    surface = Div.of(context).currentBgColor;
                    return const IosListTile(title: 'Preview');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(surface, const Color(0xffffffff));
  });

  testWidgets('徽章显示上限和零值，带方向的分隔线与箭头跟随 RTL', (tester) async {
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: .min,
          children: [
            const Badge(value: 123),
            const Badge(value: 0),
            const Badge(value: 0, showZero: true),
            const Badge(isDot: true, child: Div(child: 'Avatar')),
            const Padding(
              key: ValueKey(#insets),
              padding: EdgeInsetsDirectional.only(start: 30, end: 10),
              child: Divider(),
            ),
            IosListTile(title: 'Inbox', onTap: (_) {}),
          ],
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    expect(label('99+'), findsOneWidget);
    expect(label('0'), findsOneWidget);
    expect(label('Avatar'), findsOneWidget);
    final line = find.byType(Divider);
    expect(tester.getSize(line), const Size(280, .5));
    expect(tester.getTopLeft(line).dx, tester.getTopLeft(find.byKey(const ValueKey(#insets))).dx + 10);
    final icon = find.descendant(of: find.byType(IosListTileChevron), matching: find.byType(Icon));
    expect(tester.widget<Icon>(icon).matchTextDirection, isTrue);
  });
}
