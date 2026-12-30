import 'demo_imports.dart';

/// 示例标题独立于卡面，保持标题语义，允许窄屏或放大字号折行。
class DemoTitle extends StatelessWidget {
  const DemoTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Div(
    semantics: .new(container: true, header: true),
    child: Div(
      style: const Style(fontSize: 16, lineHeight: 1.5, fontWeight: .w600),
      child: title,
    ),
  );
}

/// 示例卡面跟随 AndroidComponents 的配色与投影，外部留白由画廊统一控制。
class MyCard extends StatelessWidget {
  const MyCard({super.key, required this.title, this.inset = true, required this.child});

  final String title;

  /// 列表和菜单栏自己提供留白，整行反馈应贴到卡片两边。
  final bool inset;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoTitle(title),
      AndroidCard(
        child: !inset
            ? child
            : LayoutBuilder(
                builder: (context, constraints) => Padding(
                  padding: .all(constraints.maxWidth < 360 ? 12 : 20),
                  // 给短内容完整行宽，让 Column 和 Wrap 根据当前文字方向决定起始边。
                  child: SizedBox(width: double.infinity, child: child),
                ),
              ),
      ),
    ],
  );
}
