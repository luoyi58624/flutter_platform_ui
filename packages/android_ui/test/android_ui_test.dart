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
  testWidgets('应用预设统一作用于各子树，自定义反馈可显式关闭工具栏', (tester) async {
    final seen = <Components>[];
    for (final preset in const [Components(), AndroidComponents(), _NoToolbarComponents(), Components()]) {
      Components.instance = preset;
      await tester.pumpWidget(
        App(
          child: Builder(
            builder: (context) {
              seen.add(Components.instance);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    }
    expect(seen, const [Components(), AndroidComponents(), _NoToolbarComponents(), Components()]);
    final m2 = seen[1].selectionStyle;
    expect(m2, same(const AndroidSelectionStyle()));
    expect(m2.contextMenuBuilder, AndroidSelectionMenus.contextMenu);
    expect(m2.floatingToolbarBuilder, AndroidSelectionMenus.toolbar);
    final context = tester.element(find.byType(App));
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
    const field = Input.textarea(style: local, minLine: 4, maxLine: 4);
    expect(const Input().style, isNull);
    expect(field.style, same(local));
    expect(field.maxLine, 4);
    expect(field.minLine, 4);
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: const .new(0xff000000),
          builder: (_, _) => const Center(child: SizedBox(width: 180, child: field)),
        ),
      ),
    );
    expect(tester.state(find.byWidget(field)), isA<InputState>());
  });
}
