import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Divider, ListTile;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  Widget host(Widget child, {Brightness brightness = .light}) {
    Components.instance = const AndroidComponents();
    return MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: .ltr,
        child: ThemeModeProvider(
          data: ThemeModeData(brightness: brightness),
          child: App(
            child: Center(child: SizedBox(width: 320, child: child)),
          ),
        ),
      ),
    );
  }

  final rows = find.byType(ListTile);
  final waves = find.byWidgetPredicate(
    (w) => w is Div && w.style?.bgColor != null && w.style?.animation?.isNotEmpty == true,
  );

  testWidgets('分组行沿用 M2 预设配色，按单行、双行和实际内容确定高度', (tester) async {
    await tester.pumpWidget(
      host(
        const AndroidListGroup(
          divider: Divider(),
          children: [
            AndroidListTile(leading: Icons.home, title: '首页'),
            AndroidListTile(title: '设置', subtitle: '主题和排版', trailing: Icons.settings),
            AndroidListTile(title: SizedBox(height: 80)),
          ],
        ),
      ),
    );
    expect(rows, findsNWidgets(3));
    expect(tester.getSize(rows.first), const Size(320, 56));
    expect(tester.getSize(rows.at(1)).height, 72);
    expect(tester.getSize(rows.last).height, 96);
    expect(find.byType(Divider), findsNWidgets(2));
    expect(tester.widget<ListTile>(rows.first).style?.color, const Color(0xff242424));
  });

  testWidgets('M2 分组覆盖品牌行距和字号，局部行样式仍优先，嵌套行不继承外组', (tester) async {
    const title = SizedBox.square(dimension: 10);
    const children = [
      AndroidListTile(title: title, leading: Icons.home),
      AndroidListTile(title: '设置', style: .new(fontSize: 19)),
      AndroidListTile(title: AndroidListTile(title: '嵌套')),
    ];
    for (final gap in [8.0, 16.0]) {
      await tester.pumpWidget(
        host(AndroidListGroup(spacing: gap, leadingWidth: 36, itemStyle: const .new(fontSize: 17), children: children)),
      );
      expect(tester.getTopLeft(find.byWidget(title)).dx - tester.getTopLeft(rows.first).dx, 16 + 36 + gap);
      final tiles = tester.widgetList<ListTile>(rows).toList();
      expect(tiles.map((row) => row.style?.fontSize), [17, 19, 17, 16]);
      expect(tiles.last.spacing, 16);
    }
  });

  testWidgets('选中底色跟随明暗环境，局部样式覆盖祖先的行样式', (tester) async {
    const primary = Color(0xff448899);
    for (final mode in Brightness.values) {
      await tester.pumpWidget(
        host(
          const Div(
            style: .new(vars: {ThemeType.primary: primary, Tokens.listTile: Style(minHeight: 60, iconSize: 30)}),
            child: AndroidListTile(title: '选中', selected: true, style: .new(minHeight: 64)),
          ),
          brightness: mode,
        ),
      );
      final tile = tester.widget<ListTile>(rows);
      expect(tile.selected, isTrue);
      expect(tile.style?.bgColor, primary.withValues(alpha: mode == .dark ? .16 : .08));
      // 选中色仍决定背景；遇到对比不足的主题色，正文必须向黑或白调整。
      final background = Color.alphaBlend(tile.style!.bgColor!, Div.of(tester.element(rows)).currentBgColor);
      final fg = tile.style!.color!.computeLuminance() + .05;
      final bg = background.computeLuminance() + .05;
      expect(fg > bg ? fg / bg : bg / fg, greaterThanOrEqualTo(4.5));
      expect(tile.style?.iconSize, 30);
      expect(tester.getSize(rows).height, 64);
    }
  });

  testWidgets('仅可用行显示按压波纹，点击尾部图标按钮不重复激活整行', (tester) async {
    var taps = 0;
    var actions = 0;
    await tester.pumpWidget(
      host(
        AndroidListGroup(
          children: [
            AndroidListTile(
              title: '文档',
              onTap: (_) => taps++,
              trailing: AndroidIconButton(icon: Icons.more_vert, onTap: (_) => actions++),
            ),
            AndroidListTile(title: '禁用', disabled: true, onTap: (_) => taps++),
            const AndroidListTile(title: '说明'),
          ],
        ),
      ),
    );
    expect(tester.widget<ListTile>(rows.first).style?.onTap?.bgColor, isNull);
    for (final i in [1, 2, 0]) {
      final press = await tester.startGesture(tester.getCenter(rows.at(i)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(waves, i == 0 ? findsOneWidget : findsNothing);
      await press.up();
      await tester.pumpAndSettle();
    }
    expect(taps, 1);
    final action = await tester.startGesture(tester.getCenter(find.byType(AndroidIconButton)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(waves, findsOneWidget);
    await action.up();
    await tester.pumpAndSettle();
    expect(actions, 1);
    expect(taps, 1);
  });
}
