import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 示例页的返回导航和独立内容区，避免标题栏被纳入选区或菜单触发区。
class ExamplePage extends StatelessWidget {
  const ExamplePage({super.key, required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Div(
    style: const Style(bgColor: Color(0xffffffff), color: Color(0xff17253d)),
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              spacing: 12,
              children: [
                Button(
                  key: const ValueKey('back'),
                  semanticLabel: '返回上一页',
                  style: const Style(
                    width: 40,
                    height: 40,
                    cursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.all(Radius.circular(10)),
                    iconColor: Color(0xff2861dd),
                    onHover: Style(bgColor: Color(0xffedf3ff)),
                    onFocusVisible: Style(border: Border.all(borderColor: Color(0xff2861dd))),
                  ),
                  onTap: (_) => Navigator.of(context).pop(),
                  child: const Icon.svg(
                    '<svg viewBox="0 0 24 24"><path d="M20 12H4m7-7-7 7 7 7" stroke="currentColor" '
                    'stroke-width="2" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>',
                    size: 22,
                  ),
                ),
                Expanded(
                  child: Div(
                    style: const Style(fontSize: 17, fontWeight: .w600),
                    child: title,
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          const Div(style: Style(height: 1, bgColor: Color(0xffe6eaf1))),
          Expanded(child: child),
        ],
      ),
    ),
  );
}
