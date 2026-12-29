import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

import 'preview.g.dart';

/// Build only the selected example when opening a gallery route.
class ExampleGallery extends StatelessWidget {
  const ExampleGallery({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    title: 'Flutter Platform UI',
    color: const .new(0xff087565),
    supportedLocales: const [.new('en', 'US')],
    localizationsDelegates: M2Components.localizationsDelegates,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    builder: (_, navigator) => ComponentProvider(
      components: const M2Components(),
      style: const .new(vars: {ThemeType.primary: Color(0xff087565)}),
      child: navigator!,
    ),
    routes: {
      '/': _index,
      for (final entry in exampleIndex)
        '/${entry.id}': (_) => Scaffold(
          appBar: M2AppBar(title: entry.preview.name ?? entry.id),
          body: entry.build(),
        ),
    },
  );

  Widget _index(BuildContext context) => Scaffold(
    appBar: const M2AppBar(title: 'Flutter Platform UI'),
    body: Scroll(
      children: [
        VirtualList.builder(
          itemCount: exampleIndex.length,
          itemBuilder: (context, index) {
            final entry = exampleIndex[index];
            final group = entry.preview.group;
            return Column(
              crossAxisAlignment: .start,
              children: [
                if (index == 0 ||
                    exampleIndex[index - 1].preview.group != group)
                  Div(
                    style: const .new(
                      padding: .fromLTRB(16, 20, 16, 6),
                      fontSize: 16,
                      fontWeight: .w600,
                    ),
                    child: group,
                  ),
                M2ListTile(
                  title: entry.preview.name ?? entry.id,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: (_) => Navigator.pushNamed(context, '/${entry.id}'),
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
