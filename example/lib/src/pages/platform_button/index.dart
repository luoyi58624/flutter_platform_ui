import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../example_page.dart';
import 'button.dart';

export 'button.dart' show Button, ButtonState, PlatformComponents;

/// 桌面端为每个按钮创建独立的桌面状态。
class DesktopComponents extends PlatformComponents {
  @override
  DesktopButtonState createButtonState() => .new();
}

/// 移动端使用同一份按钮声明，替换其状态实现。
class MobileComponents extends PlatformComponents {
  @override
  MobileButtonState createButtonState() => .new();
}

/// 桌面按钮使用紧凑布局和鼠标悬停反馈。
class DesktopButtonState extends ButtonState {
  @override
  Style get defaultStyle => const .new(
    alignment: .center,
    widthFactor: 1,
    padding: .symmetric(horizontal: 20, vertical: 9),
    borderRadius: .all(.circular(6)),
    color: .new(0xffffffff),
    bgColor: .new(0xff2861dd),
    cursor: SystemMouseCursors.click,
    onHover: .new(bgColor: .new(0xff174fcd)),
    onTap: .new(bgColor: .new(0xff133fa4)),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 3, outlineColor: .new(0xff2861dd))),
    onDisabled: .new(opacity: .4),
  );
}

/// 移动按钮增大触控区域，按下时降低不透明度。
class MobileButtonState extends ButtonState {
  @override
  Style get defaultStyle => const .new(
    alignment: .center,
    widthFactor: 1,
    minHeight: 48,
    padding: .symmetric(horizontal: 32, vertical: 12),
    borderRadius: .all(.circular(32)),
    fontSize: 16,
    fontWeight: .w600,
    color: .new(0xffffffff),
    bgColor: .new(0xff087766),
    cursor: SystemMouseCursors.click,
    onTap: .new(opacity: .7),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 3, outlineColor: .new(0xff087766))),
    onDisabled: .new(opacity: .4),
  );
}

/// 点击同一个 [Button] 声明，在桌面和移动实现之间切换。
class PlatfromCompoentExample extends StatefulWidget {
  const new({super.key});

  @override
  State<PlatfromCompoentExample> createState() => _PlatformExampleState();
}

class _PlatformExampleState extends State<PlatfromCompoentExample> {
  late final PlatformComponents _previous;

  @override
  void initState() {
    super.initState();
    _previous = PlatformComponents.instance;
    PlatformComponents.instance = DesktopComponents();
  }

  @override
  void dispose() {
    PlatformComponents.instance = _previous;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final components = PlatformComponents.instance;
    final desktop = components is DesktopComponents;
    return ExamplePage(
      title: '按钮多态',
      child: Center(
        child: Column(
          mainAxisSize: .min,
          spacing: 16,
          children: [
            Div(
              style: const .new(fontSize: 20, fontWeight: .w600),
              child: desktop ? '桌面端' : '移动端',
            ),
            Div(child: '${components.runtimeType}'),
            Button(
              // 同类型、同 Key 的按钮会复用旧 State。只在切换实例时重新挂载此按钮。
              key: ObjectKey(components),
              autofocus: true,
              onTap: (_) => setState(() {
                PlatformComponents.instance = desktop ? MobileComponents() : DesktopComponents();
              }),
              child: '切换实现',
            ),
          ],
        ),
      ),
    );
  }
}
