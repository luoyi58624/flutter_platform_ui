import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:example/src/examples/win/layout/index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const taskbar = Key('taskbar');
  const window = Key('window');
  const fill = Style(width: '100%', height: '100%');
  final background = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == const Color(0xff0078d7));

  Widget desktop() => Directionality(
    textDirection: TextDirection.ltr,
    child: Win10Layout(
      wallpaper: null,
      taskbar: const Div(key: taskbar, style: fill),
      windows: const [
        Positioned.fill(
          child: Div(
            key: window,
            style: Style(pointerEvents: .none),
          ),
        ),
      ],
      desktop: Win10DesktopGrid(
        trailing: const [
          Div(key: ValueKey(9), style: fill),
          Div(key: ValueKey(10), style: fill),
        ],
        children: List.generate(9, (i) => Div(key: ValueKey(i), style: fill)),
      ),
    ),
  );

  testWidgets('默认从资源包加载 Win10 壁纸并铺满屏幕', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Win10Layout(desktop: Div(), taskbar: Div()),
      ),
    );
    final image = tester.widget<Div>(background).style!.backgroundImage!;
    expect(image.image, const AssetImage('assets/desktop.jpg'));
    expect(image.fit, BoxFit.cover);
    expect(tester.getSize(background), tester.getSize(find.byType(Win10Layout)));
    final context = tester.element(background);
    await tester.runAsync(() => precacheImage(image.image, context));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('175% 缩放时任务栏独占底部，工作区每列八项，右侧图标靠右', (tester) async {
    tester.view.devicePixelRatio = 1.75;
    tester.view.physicalSize = const Size(2560, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(desktop());
    final bar = tester.getRect(find.byKey(taskbar));
    expect(bar.height, 40);
    expect(bar.top, 1530 / 1.75);
    expect(tester.getRect(find.byKey(window)).bottom, bar.top);
    Offset position(int i) => tester.getTopLeft(find.byKey(ValueKey(i)));
    expect(position(7), const Offset(0, 728));
    expect(position(8), const Offset(76, 0));
    expect(position(9), const Offset(1292, 0));
    expect(position(10), const Offset(1368, 0));
  });

  testWidgets('纯色桌面不创建图片，窗口缩小时图标换列且可横向滚动', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 250);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(desktop());
    expect(tester.widget<Div>(background).style!.backgroundImage, isNull);
    expect(tester.getTopLeft(find.byKey(const ValueKey(9))), const Offset(304, 104));
    final last = find.byKey(const ValueKey(10));
    expect(tester.getTopLeft(last).dx, 380);
    await tester.drag(find.byType(Scroll), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopRight(last).dx, 320);
  });
}
