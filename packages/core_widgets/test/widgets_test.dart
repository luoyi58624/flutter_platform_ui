import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class const _MenuComponents(final SelectionStyle _style) extends Components {
  @override
  SelectionStyle get selectionStyle => _style;
}

class _MenuStyle extends SelectionStyle {
  const _MenuStyle(this.contextMenuBuilder);
  @override
  final SelectionMenuBuilder? contextMenuBuilder;
}

void main() {
  testWidgets('右键菜单可自定义、关闭和恢复默认；旧面板不能控制新一轮选区', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const panel = SizedBox(key: ValueKey('custom'), width: 92, height: 30);
    const body = Text('core selection');
    late SelectionMenuState active;
    final style = _MenuStyle((context, state) {
      active = state;
      return const Center(child: panel);
    });

    Future<void> mount({required bool enabled, SelectionStyle? preset}) async {
      Components.instance = _MenuComponents(preset ?? style);
      await tester.pumpWidget(
        App(
          child: WidgetsApp(
            color: const Color(0xff000000),
            builder: (_, _) => Overlay.wrap(
              child: Center(
                child: SelectionArea(controller: controller, contextMenuEnabled: enabled, child: body),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.selectAll();
      await tester.pumpAndSettle();
    }

    Future<Offset> open() async {
      final point = tester.getCenter(find.byWidget(body));
      await tester.tapAt(point, buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      return point;
    }

    await mount(enabled: false);
    await open();
    expect(find.byWidget(panel), findsNothing);
    await mount(enabled: true);
    final position = await open();
    expect(find.byWidget(panel), findsOneWidget);
    final first = active;
    expect(first.type, SelectionMenuType.contextMenu);
    expect(first.geometry.value.anchor.topLeft, position);
    expect(first.canCopy, isTrue);
    expect(first.hasSelection, isTrue);
    expect(first.selectedText, 'core selection');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(first.isActive, isFalse);
    expect(find.byWidget(panel), findsNothing);
    expect(controller.text, 'core selection');

    await open();
    expect(active, isNot(same(first)));
    first.clearSelection();
    first.close();
    await tester.pumpAndSettle();
    expect(active.isActive, isTrue);
    expect(controller.text, 'core selection');
    active.close();
    await tester.pumpAndSettle();
    expect(find.byWidget(panel), findsNothing);
    await open();
    expect(active.isActive, isTrue);
    await mount(enabled: true, preset: const _MenuStyle(null));
    await tester.pumpAndSettle();
    expect(active.isActive, isFalse);
    await open();
    expect(find.byWidget(panel), findsNothing);
    expect(find.byType(Menu), findsNothing);
    expect(controller.text, 'core selection');

    await mount(enabled: true, preset: const SelectionStyle());
    await open();
    final items = tester.widget<Menu>(find.byType(Menu)).items;
    expect(items.map((item) => item.shortcut), [Shortcut.copy, Shortcut.selectAll]);
    expect(items.every((item) => !item.disabled && item.onPressed != null), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
