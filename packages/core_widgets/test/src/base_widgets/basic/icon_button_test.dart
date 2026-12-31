import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _Icons extends Components {
  @override
  _IconState createIconButtonState() => .new();

  @override
  ButtonState createButtonState() => throw StateError('图标按钮不应再创建普通按钮');
}

class _IconState extends IconButtonState {
  @override
  Style buildDefaultStyle() => super.buildDefaultStyle().merge(const .new(iconColor: .new(0xff225577)));
}

void main() {
  final buttons = find.byType(IconButton);
  final surface = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);

  testWidgets('图标按钮只调用自己的工厂，每个挂载位置各有一个状态和一个交互节点', (tester) async {
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = _Icons();
    const icon = SizedBox.square(dimension: 18);
    const button = IconButton(icon: icon, tooltip: '');
    await tester.pumpWidget(
      const Div(
        style: .new(vars: {Tokens.iconButton: IconButtonThemeData(size: 18)}),
        child: Column(children: [button, button]),
      ),
    );
    expect(surface, findsNWidgets(2));
    expect(find.byType(Tooltip), findsNothing);
    final first = tester.state<_IconState>(buttons.first);
    expect(first, isNot(same(tester.state<_IconState>(buttons.last))));
    expect(first.widget.icon, same(icon));
    expect(tester.widget<Div>(surface.first).style, same(first.style));
    expect(first.style.iconColor, const Color(0xff225577));
    expect(tester.getSize(surface.first), const Size.square(18));
  });

  testWidgets('图标热区与普通按钮主题隔离，局部样式只覆盖指定的字段', (tester) async {
    Widget page(double extent) => Directionality(
      textDirection: .ltr,
      child: Div(
        style: .new(
          vars: {
            Tokens.button: const ButtonThemeData(minWidth: 100, padding: .all(20)),
            Tokens.iconButton: IconButtonThemeData(size: extent, iconSize: 20),
          },
        ),
        child: const Center(
          child: IconButton(
            icon: IconData(0xe001),
            style: .new(width: 26, iconColor: .new(0xff124578)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(40));
    final state = tester.state<IconButtonState>(buttons);
    expect(tester.getSize(surface), const Size(26, 40));
    expect(tester.widget<Div>(surface).style, same(state.style));
    expect(state.style.padding, isNull);
    expect(state.style.iconSize, 20);
    expect(state.style.iconColor, const Color(0xff124578));
    await tester.pumpWidget(page(32));
    expect(tester.state(buttons), same(state));
    expect(state.style.height, 32);
    expect(tester.getSize(surface), const Size(26, 32));
  });

  testWidgets('指针、键盘和读屏共用当前回调，禁用和加载期间旧语义也不能激活', (tester) async {
    final calls = <String>[];
    Widget page({bool disabled = false, bool loading = false, String label = '收藏'}) => Directionality(
      textDirection: .ltr,
      child: App(
        child: Center(
          child: IconButton(
            icon: const SizedBox.square(dimension: 24),
            semanticLabel: label,
            disabled: disabled,
            loading: loading,
            event: .new(onTap: (_) => calls.add(label)),
            onTap: (_) => fail('显式 event.onTap 优先'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page());
    await tester.pump();
    final box = tester.renderObject<RenderDiv>(surface);
    final activate = box.semantics!.properties.onTap!;
    final originalSize = box.size;
    expect(box.semantics!.properties.label, '收藏');
    await tester.tap(surface);
    final target = tester.element(surface);
    FocusManager.instance.rootScope.traversalDescendants.singleWhere((node) => node.context == target).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    activate();
    expect(calls, ['收藏', '收藏', '收藏']);
    for (final loading in [false, true]) {
      await tester.pumpWidget(page(disabled: !loading, loading: loading));
      expect(box.semantics!.properties.onTap, isNull);
      expect(box.size, originalSize);
      expect(find.byType(Progress), loading ? findsOneWidget : findsNothing);
      activate();
      await tester.tap(surface, warnIfMissed: false);
      expect(calls, hasLength(3));
    }
    await tester.pumpWidget(page(label: '取消'));
    expect(box.semantics!.properties.label, '取消');
    activate();
    expect(calls.last, '取消');
  });
}
