import 'package:material_ui/material_ui.dart';

import 'preview.g.dart';

/// 独立运行文档时按名称打开一个示例；目录只持有预览函数，不预先创建示例。
class ExampleGallery extends StatelessWidget {
  const ExampleGallery({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Flutter Platform UI',
    theme: ThemeData(colorSchemeSeed: const Color(0xff087565), splashFactory: InkRipple.splashFactory),
    routes: {
      '/': _index,
      for (final entry in exampleIndex)
        '/${entry.id}': (_) => Scaffold(
          appBar: AppBar(title: Text(entry.preview.name ?? entry.id)),
          body: SafeArea(child: entry.build()),
        ),
    },
  );

  Widget _index(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Flutter Platform UI')),
    body: ListView.builder(
      itemCount: exampleIndex.length,
      itemBuilder: (context, index) {
        final entry = exampleIndex[index];
        final group = entry.preview.group;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (index == 0 || exampleIndex[index - 1].preview.group != group)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
                child: Text(group, style: Theme.of(context).textTheme.titleMedium),
              ),
            ListTile(
              title: Text(entry.preview.name ?? entry.id),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pushNamed(context, '/${entry.id}'),
            ),
          ],
        );
      },
    ),
  );
}
