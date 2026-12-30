import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

class _NoToolbarComponents extends AndroidComponents {
  const _NoToolbarComponents();

  @override
  SelectionStyle get selectionStyle => const _NoToolbar();
}

class _NoToolbar extends AndroidSelectionStyle {
  const _NoToolbar();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => null;
}

void main() {
  testWidgets('根预设、子树覆写与核心预设互不影响，显式 null 不回退', (tester) async {
    final seen = <Components>[];
    Widget read() => Builder(
      builder: (context) {
        seen.add(ComponentProvider.of(context));
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(
      Column(
        children: [
          read(),
          ComponentProvider(
            components: const AndroidComponents(),
            child: Column(
              children: [
                read(),
                ComponentProvider(components: const _NoToolbarComponents(), child: read()),
                ComponentProvider(components: const Components(), child: read()),
              ],
            ),
          ),
        ],
      ),
    );
    expect(seen, const [Components(), AndroidComponents(), _NoToolbarComponents(), Components()]);
    final m2 = seen[1].selectionStyle;
    expect(m2, same(const AndroidSelectionStyle()));
    expect(m2.contextMenuBuilder, AndroidSelectionMenus.contextMenu);
    expect(m2.floatingToolbarBuilder, AndroidSelectionMenus.toolbar);
    final context = tester.element(find.byType(Column).first);
    for (final components in seen) {
      expect(components.scrollbarBuilder(context), isA<AndroidScrollbar>());
      expect(components.refresherBuilder(context), isA<AndroidRefresher>());
    }
    expect(seen[2].selectionStyle.floatingToolbarBuilder, isNull);
    expect(seen[2].selectionStyle.contextMenuBuilder, m2.contextMenuBuilder);
    final core = seen.last.selectionStyle;
    expect(core.handleBuilder, buildAndroidHandle);
    for (final direction in SelectionHandleDirection.values) {
      SelectionHandleSpec handle(SelectionStyle style) =>
          style.handleBuilder!(context, direction: direction, color: const Color(0xff123456), stemLength: 24)!;
      final native = handle(core);
      final actual = handle(m2);
      expect(actual.size, native.size);
      expect(actual.anchor, native.anchor);
      expect(actual.child.runtimeType, native.child.runtimeType);
    }
    expect(core.magnifierSize, m2.magnifierSize);
    expect(m2.magnifierBuilder, buildAndroidMagnifier);
    expect(core.magnifierBuilder, m2.magnifierBuilder);
    expect(core.contextMenuBuilder, m2.contextMenuBuilder);
    expect(core.floatingToolbarBuilder, SelectionMenus.toolbar);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('成品入口提供输入框预设，局部样式和多行配置直接送到底层', (tester) async {
    const local = Style(padding: EdgeInsets.all(7));
    const field = AndroidInput.textarea(style: local, rows: 4);
    expect(const AndroidInput().style, isNull);
    expect(field.style, same(local));
    expect(field.maxLine, 4);
    expect(field.minLine, 4);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff000000),
        builder: (_, _) => const ComponentProvider(
          components: AndroidComponents(),
          child: Center(child: SizedBox(width: 180, child: field)),
        ),
      ),
    );
    expect(tester.state(find.byWidget(field)), isA<InputState>());
  });
}
