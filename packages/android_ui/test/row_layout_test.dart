import 'package:core_widgets/base_widgets.dart' show ListTile;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  Finder slot(Object value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
  final rows = find.byType(ListTile);

  testWidgets('图标与头像共用标题起边；宽前缀让出实际宽度，无前缀不空占一列', (t) async {
    const avatar = SizedBox.square(dimension: 40);
    const wide = SizedBox(width: 56, height: 32);
    for (final direction in TextDirection.values) {
      await t.pumpWidget(
        AndroidTestHost.build(
          const SizedBox(
            width: 320,
            child: AndroidListGroup(
              divider: Padding(
                padding: EdgeInsetsDirectional.only(start: AndroidListTile.titleInset),
                child: AndroidDivider(),
              ),
              children: [
                AndroidListTile(leading: Icons.home, title: '首页', trailing: Icons.chevron_right),
                AndroidListTile(leading: avatar, title: '头像', subtitle: '介绍'),
                AndroidListTile(leading: wide, title: '宽图'),
                AndroidListTile(title: '纯文本'),
              ],
            ),
          ),
          direction: direction,
        ),
      );
      final frame = t.getRect(rows.first);
      double inset(Finder child) =>
          direction == .ltr ? t.getRect(child).left - frame.left : frame.right - t.getRect(child).right;
      expect(inset(slot('首页')), 72);
      expect(inset(slot('头像')), 72);
      expect(inset(slot('介绍')), 72);
      expect(inset(find.byType(AndroidDivider).first), 72);
      expect(inset(slot('宽图')), 88);
      expect(inset(slot('纯文本')), 16);
      expect(t.getCenter(slot(Icons.home)).dx, t.getCenter(find.byWidget(avatar)).dx);
      for (final value in [Icons.home, '首页', Icons.chevron_right]) {
        expect(t.getCenter(slot(value)).dy, frame.center.dy);
      }
      expect(t.getCenter(find.byWidget(avatar)).dy, t.getCenter(rows.at(1)).dy);
    }
  });

  testWidgets('56 高的单行保留尾部 48×48 的独立热区，触及边缘不会同时激活列表', (t) async {
    var actions = 0;
    var taps = 0;
    await t.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: AndroidListTile(
            title: '文档',
            onTap: (_) => taps++,
            trailing: AndroidIconButton(icon: Icons.more_vert, onTap: (_) => actions++),
          ),
        ),
      ),
    );
    final action = t.getRect(find.byType(AndroidIconButton));
    expect(action.size, const Size.square(48));
    expect(t.getSize(rows).height, 56);
    expect(action.center.dy, t.getCenter(rows).dy);
    await t.tapAt(action.centerLeft + const Offset(1, 0));
    await t.pumpAndSettle();
    expect(actions, 1);
    expect(taps, 0);
  });

  testWidgets('禁用整行后行和尾部操作都不可激活，恢复后仍单独响应', (t) async {
    var actions = 0;
    for (final disabled in [true, false]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 320,
            child: AndroidListTile(
              title: '文件',
              disabled: disabled,
              onTap: (_) => actions += 10,
              trailing: AndroidIconButton(icon: Icons.more_vert, onTap: (_) => actions++),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(find.byType(AndroidIconButton)));
      await t.pumpAndSettle();
      expect(actions, disabled ? 0 : 1);
      await t.tapAt(t.getCenter(rows));
      await t.pumpAndSettle();
      expect(actions, disabled ? 0 : 11);
    }
  });

  testWidgets('窄屏大字下长尾注只占一行，标题仍有空间，核心 Text 继承深色行内字体', (t) async {
    const note = '非常长的尾部辅助信息';
    const custom = Text(note);
    const description = Text('说明');
    const title = Text('标题');
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    for (final tight in [true, false]) {
      const row = AndroidListTile(leading: Icons.star, title: title, subtitle: description, trailing: custom);
      await t.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(minWidth: tight ? 248 : 0, maxWidth: 248),
            child: row,
          ),
          brightness: .dark,
        ),
      );
      expect(t.takeException(), isNull);
      final rect = t.getRect(slot(custom));
      expect(rect.width, lessThanOrEqualTo(70));
      expect(rect.height, lessThanOrEqualTo(25));
      expect(t.getRect(find.byWidget(title)).right, lessThanOrEqualTo(rect.left - 16));
      final headline = Div.of(t.element(find.byWidget(title))).textStyle;
      final detail = Div.of(t.element(find.byWidget(description))).textStyle;
      expect(headline.fontSize, 16);
      expect(detail.fontSize, 14);
      expect(headline.color!.computeLuminance(), greaterThan(.6));
      expect(detail.color, isNot(headline.color));
    }
  });

  testWidgets('任意尾部组件都能拿到有限宽度，不会把窄屏标题挤出视口', (t) async {
    const wide = SizedBox(width: 500, height: 32);
    for (final tight in [true, false]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(minWidth: tight ? 248 : 0, maxWidth: 248),
            child: const AndroidListTile(leading: Icons.star, title: '标题', trailing: wide),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      final title = t.getRect(slot('标题'));
      final custom = t.getRect(find.byWidget(wide));
      expect(title.width, greaterThan(0));
      expect(custom.left, greaterThanOrEqualTo(title.right + 16));
      expect(custom.right, lessThanOrEqualTo(t.getRect(rows).right - 16));
      expect(custom.height, 32);
    }
  });

  testWidgets('字符串尾注跟随行宽重新限宽，禁用时标题、说明、尾注只淡化一次', (t) async {
    const note = '这一段很长的辅助信息应当省略而不是挤掉标题';
    for (final width in [360.0, 216.0, 320.0]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: width,
            child: const AndroidListTile(title: '标题', subtitle: '说明', trailing: note, disabled: true),
          ),
        ),
      );
      await t.pumpAndSettle();
      final accessory = t.getRect(slot(note));
      expect(accessory.width, lessThanOrEqualTo((width - 32) * .32 + .01));
      expect(accessory.height, lessThanOrEqualTo(17));
      expect(t.getRect(rows).right - accessory.right, 16);
      for (final text in ['标题', '说明', note]) {
        final style = t.renderObject<RenderDiv>(slot(text)).committedResolvedStyle;
        expect(style.textStyle.color!.a, closeTo(.38, .001));
      }
    }
  });

  testWidgets('品牌色与卡面相同时，列表保留选中层，菜单以可读的行尾勾选框表达选中', (t) async {
    for (final surface in const [Color(0xffffffff), Color(0xff121212)]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(
              vars: {ThemeType.primary: surface, ThemeType.secondary: surface, Tokens.currentBgColor: surface},
            ),
            child: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: .min,
                children: [
                  AndroidListTile(title: '当前', selected: true, onTap: (_) {}),
                  AndroidMenu(
                    style: .new(style: .new(bgColor: surface)),
                    items: const [AndroidMenuItem(title: '选中', selected: true)],
                  ),
                ],
              ),
            ),
          ),
          brightness: surface.isDark ? .dark : .light,
        ),
      );
      await t.pumpAndSettle();
      final tile = t.widget<ListTile>(rows).style!;
      final menu = find.ancestor(
        of: slot('选中'),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.checked == true),
      );
      final command = t.widget<Div>(menu).style!;
      expect(command.bgColor, isNull);
      expect(command.onSelected?.bgColor, isNull);
      final mark = t.widget<Icon>(find.byWidgetPredicate((w) => w is Icon && w.child == Icons.check_box));
      final border = Color.alphaBlend(mark.color!, surface).computeLuminance() + .05;
      final panel = surface.computeLuminance() + .05;
      expect(border > panel ? border / panel : panel / border, greaterThanOrEqualTo(3));
      for (final layer in [tile.bgColor!, tile.onHover!.bgColor!, tile.onFocusVisible!.bgColor!]) {
        final background = Color.alphaBlend(layer, surface);
        expect(background, isNot(surface));
        final fg = tile.color!.computeLuminance() + .05;
        final bg = background.computeLuminance() + .05;
        expect(fg > bg ? fg / bg : bg / fg, greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('自定义弹出菜单里双行和大字按内容增高，不被单行高度裁掉', (t) async {
    final key = GlobalKey<PopupState>();
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          popupKey: key,
          builder: (_) => const AndroidListTile(title: '打开', subtitle: '最近文件'),
          child: const SizedBox.square(dimension: 48),
        ),
      ),
    );
    key.currentState!.open();
    await t.pumpAndSettle();
    final tile = t.getRect(rows);
    expect(tile.height, greaterThan(72));
    expect(t.getRect(slot('最近文件')).bottom, lessThanOrEqualTo(tile.bottom - 8));
    expect(key.currentState!.geometry!.panelRect.height, tile.height + 16);
    key.currentState!.close();
    await t.pumpAndSettle();
  });
}
