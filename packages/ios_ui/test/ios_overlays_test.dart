import 'dart:async';

import 'package:core_widgets/cores.dart' show Div, PopupState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {IosVersion version = .ios26}) {
    Components.instance = IosComponents(version: version);
    return App(
      child: WidgetsApp(
        color: const .new(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (context, navigator) => navigator!,
        home: Center(child: child),
      ),
    );
  }

  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('确认框拒绝重复提交；异步检查失败后可重试，通过才返回 true', (tester) async {
    await tester.pumpWidget(host(const Div(child: '首页')));
    final pending = Completer<bool>();
    var calls = 0;
    final result = IosAlertDialog.show(
      tester.element(label('首页')),
      title: '移除？',
      content: '清单将移至回收站。',
      isDestructiveAction: true,
      onConfirm: () => ++calls == 1 ? pending.future : true,
    );
    await tester.pumpAndSettle();
    final position = tester.getCenter(label('确定'));
    await tester.tapAt(position);
    await tester.pump();
    expect(find.byType(IosActivityIndicator), findsOneWidget);
    await tester.tapAt(position);
    await tester.tap(label('取消'), warnIfMissed: false);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(calls, 1);
    expect(find.byType(IosAlertDialog), findsOneWidget);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(label('确定'), findsOneWidget);
    await tester.tap(label('确定'));
    await tester.pumpAndSettle();
    expect(find.byType(IosAlertDialog), findsNothing);
    expect(await result, isTrue);
    expect(calls, 2);
  });

  testWidgets('确认按钮上按住滑回取消，松手只执行取消一次', (tester) async {
    await tester.pumpWidget(host(const Div(child: '首页')));
    var cancelled = 0;
    final result = IosAlertDialog.show(
      tester.element(label('首页')),
      title: '保存更改？',
      onConfirm: () => fail('滑回取消后不能确认'),
      onCancel: () => ++cancelled == 1,
    );
    await tester.pumpAndSettle();
    final confirm = tester.getCenter(label('确定'));
    await tester.dragFrom(confirm, tester.getCenter(label('取消')) - confirm, kind: .mouse);
    await tester.pumpAndSettle();
    expect(cancelled, 0);
    final drag = await tester.startGesture(confirm);
    await drag.moveTo(tester.getCenter(label('取消')));
    await tester.pump();
    expect(cancelled, 0);
    await drag.up();
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(cancelled, 1);
  });

  testWidgets('经典确认框取消或点击遮罩都返回 false，未执行危险操作', (tester) async {
    await tester.pumpWidget(host(const Div(child: '首页'), version: .ios18));
    for (final barrier in [true, false]) {
      final result = IosAlertDialog.show(
        tester.element(label('首页')),
        title: '删除？',
        dismissible: true,
        onConfirm: () => fail('不应确认'),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(barrier ? const .new(6, 6) : tester.getCenter(label('取消')));
      await tester.pumpAndSettle();
      expect(find.byType(IosAlertDialog), findsNothing);
      expect(await result, isFalse);
    }
  });

  testWidgets('长按和右键打开菜单，不误触轻点；禁用项不执行，叶子执行后关闭', (tester) async {
    final events = <String>[];
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      host(
        ContextMenu(
          popupKey: key,
          onOpenChanged: (open) => events.add(open ? '打开' : '关闭'),
          menus: [
            .new(title: '复制', onPressed: () => events.add('复制')),
            const .divider(),
            .new(
              title: '移除',
              style: const .new(color: .new(0xffff3b30), iconColor: .new(0xffff3b30)),
              disabled: true,
              onPressed: () => events.add('移除'),
            ),
          ],
          child: Button(onTap: (_) => events.add('点击'), child: '清单'),
        ),
      ),
    );
    await tester.tap(label('清单'));
    await tester.pumpAndSettle();
    expect(events, ['点击']);
    await tester.longPress(label('清单'));
    await tester.pumpAndSettle();
    expect(events, ['点击', '打开']);
    await tester.tap(label('移除'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    await tester.tap(label('复制'));
    await tester.pumpAndSettle();
    expect(events, ['点击', '打开', '复制', '关闭']);
    await tester.tap(label('清单'), kind: .mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    await tester.tapAt(const .new(3, 3));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(events.last, '关闭');
  });

  testWidgets('窄屏长说明在开关前省略，保留末尾的操作空间', (tester) async {
    final sound = ValueNotifier(false);
    addTearDown(sound.dispose);
    const info = '仅在工作日的早上播放提醒声音';
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 232,
          child: IosListSection.insetGrouped(
            children: [
              ListTile(
                title: Row(
                  mainAxisAlignment: .spaceBetween,
                  spacing: 6,
                  children: [
                    Expanded(child: Div(child: '声音')),
                    Flexible(
                      child: Div(
                        style: const .new(maxLines: 1, textOverflow: .ellipsis, fontSize: 16),
                        child: info,
                      ),
                    ),
                  ],
                ),

                trailing: Switch(modelValue: sound),
              ),
            ],
          ),
        ),
      ),
    );
    final toggle = find.byType(Switch);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(toggle).width, 64);
    expect(tester.getRect(label(info)).right, lessThanOrEqualTo(tester.getRect(toggle).left));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(sound.value, isTrue);
  });

  testWidgets('设置行和行内开关分别激活，禁用整行时不会再次切换', (tester) async {
    final sound = ValueNotifier(false);
    addTearDown(sound.dispose);
    var taps = 0;
    Widget list({bool disabled = false}) => SizedBox(
      width: 240,
      child: IosListSection.insetGrouped(
        header: '设置',
        footer: '本机生效',
        children: [
          ListTile(
            title: '声音',
            subtitle: '提示音',
            onTap: (_) => taps++,
            disabled: disabled,
            trailing: Switch(modelValue: sound),
          ),
          const ListTile(title: '时区', trailing: '上海'),
        ],
      ),
    );
    await tester.pumpWidget(host(list()));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(sound.value, isTrue);
    expect(taps, 0);
    await tester.tap(label('声音'));
    expect(taps, 1);
    await tester.pumpWidget(host(list(disabled: true), version: .ios18));
    await tester.tap(find.byType(Switch), warnIfMissed: false);
    await tester.tap(label('声音'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(sound.value, isTrue);
    expect(taps, 1);
  });
}
