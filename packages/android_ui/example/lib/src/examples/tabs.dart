import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 草稿交给输入框持有。预览页只读取上次编辑的文字，不重新创建编辑器。
class TabsExample extends StatefulWidget {
  const TabsExample({super.key});

  @override
  State<TabsExample> createState() => _TabsExampleState();
}

class _TabsExampleState extends State<TabsExample> {
  final _editor = GlobalKey<InputState>();
  final _preview = ValueNotifier('');

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '活动公告',
    child: AndroidTabs<int>(
      contentStyle: const Style(padding: .only(top: 16)),
      // 预览也会保活。每次切入才取当前正文，不让隐藏的预览随每个按键重建。
      onChanged: (tab) {
        if (tab == 2) _preview.value = _editor.currentState?.text ?? '';
      },
      tabs: [
        TabItem(
          value: 1,
          label: '草稿',
          child: AndroidInput.textarea(
            value: '周六 09:00 在湖边集合。',
            key: _editor,
            rows: 4,
            maxLength: 200,
            showWordLimit: true,
            placeholder: '输入活动安排',
          ),
        ),
        TabItem(
          value: 2,
          label: '预览',
          child: ValueListenableBuilder<String>(
            valueListenable: _preview,
            builder: (_, text, _) => Text(text.trim().isEmpty ? '还没有内容' : text, key: const Key('preview')),
          ),
        ),
        const TabItem(value: 3, label: '历史', disabled: true),
      ],
    ),
  );
}
