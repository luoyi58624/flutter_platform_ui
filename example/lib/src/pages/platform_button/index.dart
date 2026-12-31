import 'package:core_widgets/base_widgets.dart' show ButtonGroup, ButtonGroupItem;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

import '../example_page.dart';
import 'button.dart';
import 'desktop.dart';
import 'mobile.dart';

export 'button.dart' show Button, ButtonState, PlatformComponents;
export 'desktop.dart' show DesktopButtonState, DesktopComponents;
export 'mobile.dart' show MobileButtonState, MobileComponents;

/// 上方切换平台实现，下方用同一个 [Button] 声明体验点击反馈。
class PlatfromCompoentExample extends StatefulWidget {
  const new({super.key});

  @override
  State<PlatfromCompoentExample> createState() => _PlatformExampleState();
}

class _PlatformExampleState extends State<PlatfromCompoentExample> {
  static const _implementations = <ButtonGroupItem<PlatformComponents>>[
    .new(value: DesktopComponents(), child: '桌面端'),
    .new(value: MobileComponents(), child: '移动端'),
    .new(value: MobileComponents(ripple: true), child: '移动端 + 波纹'),
  ];

  int _count = 0;

  @override
  Widget build(BuildContext context) {
    final components = PlatformComponents.instance;
    return ExamplePage(
      title: '按钮多态',
      child: Column(
        children: [
          Padding(
            padding: const .fromLTRB(16, 24, 16, 10),
            child: ButtonGroup<PlatformComponents>.single(
              autofocus: true,
              items: _implementations,
              value: components,
              onChanged: (next) {
                if (next != null) PlatformComponents.instance = next;
              },
            ),
          ),
          const Div(
            style: .new(fontSize: 13, color: .new(0xff65738b), textAlign: .center),
            child: '切换后会返回首页，请重新进入「按钮多态」体验。',
          ),
          Expanded(
            child: Center(
              child: Column(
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
