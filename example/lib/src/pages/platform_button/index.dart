import 'package:core_widgets/base_widgets.dart' show Button, ButtonGroup, ButtonGroupItem, Components;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

import '../example_page.dart';
import 'desktop.dart';
import 'mobile.dart';

export 'package:core_widgets/base_widgets.dart' show Button, ButtonState;

export 'desktop.dart' show DesktopButtonState, DesktopComponents;
export 'mobile.dart' show MobileButtonState, MobileComponents;

/// 上方切换平台实现，下方用同一个 [Button] 声明体验点击反馈。
class PlatfromCompoentExample extends StatefulWidget {
  const new({super.key});

  @override
  State<PlatfromCompoentExample> createState() => _PlatformExampleState();
}

class _PlatformExampleState extends State<PlatfromCompoentExample> {
  static const _implementations = <ButtonGroupItem<Components>>[
    .new(value: DesktopComponents(), child: '桌面端'),
    .new(value: MobileComponents(), child: '移动端'),
    .new(value: MobileComponents(ripple: true), child: '移动端 + 波纹'),
  ];

  late final Components _original;
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _original = Components.instance;
  }

  @override
  void dispose() {
    // 只有这个预览页允许临时切换，不把演示选择留给后来打开的页面。
    Components.instance = _original;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final components = Components.instance;
    return ExamplePage(
      title: '按钮多态',
      child: Column(
        children: [
          Padding(
            padding: const .fromLTRB(16, 24, 16, 10),
            child: ButtonGroup<Components>.single(
              autofocus: true,
              items: _implementations,
              value: components,
              onChanged: (next) {
                if (next != null) setState(() => Components.instance = next);
              },
            ),
          ),
          Expanded(
            child: Center(
              child: Column(
                // 仅重挂预览区，保留页面计数、切换组焦点和导航栈。
                key: ObjectKey(components),
                mainAxisSize: .min,
                spacing: 16,
                children: [
                  Div(
                    style: const .new(fontSize: 18, fontWeight: .w600),
                    child: '${components.runtimeType}',
                  ),
                  Button(onTap: (_) => setState(() => _count++), child: '点击体验'),
                  Div(
                    style: const .new(color: .new(0xff65738b)),
                    child: '已点击 $_count 次',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
