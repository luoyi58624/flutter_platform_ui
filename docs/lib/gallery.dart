import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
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
      '/': (_) => const _GalleryHome(),
      for (final entry in exampleIndex)
        '/${entry.id}': (_) => Scaffold(
          appBar: M2AppBar(title: entry.preview.name ?? entry.id),
          body: entry.build(),
        ),
    },
  );
}

/// Keep the platform colors local to the catalog, never the example routes.
enum _Platform {
  core('Core', Icons.layers, .new(0xff087565)),
  material('Material 2', Icons.android, .new(0xff6441b6)),
  ios('iOS', Icons.apple, .new(0xff0066cc)),
  windows('Windows', Icons.window, .new(0xff00658d));

  const _Platform(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  static _Platform of(String group) => switch (group) {
    'Material 2' => .material,
    'iOS' => .ios,
    'Windows' => .windows,
    _ => .core,
  };
}

/// Group related documentation pages, not individual preview IDs.
enum _Topic {
  start('Getting started', Icons.rocket_launch_outlined),
  div('Div', Icons.layers_outlined),
  appearance('Styling & motion', Icons.palette_outlined),
  events('Events', Icons.touch_app_outlined),
  scroll('Scrolling', Icons.swap_vert),
  virtual('Virtual layouts', Icons.grid_view),
  performance('Rendering & performance', Icons.speed),
  controls('Buttons & controls', Icons.toggle_on_outlined),
  forms('Inputs & forms', Icons.edit_outlined),
  pickers('Selection & pickers', Icons.calendar_today),
  data('Lists & data', Icons.table_chart_outlined),
  navigation('Navigation', Icons.view_carousel_outlined),
  menus('Menus & overlays', Icons.more_horiz),
  feedback('Status & feedback', Icons.notifications_none),
  desktop('Desktop & windows', Icons.desktop_windows_outlined),
  more('More examples', Icons.widgets_outlined);

  const _Topic(this.title, this.icon);
  final String title;
  final IconData icon;

  static _Topic of(String page) => switch (page) {
    'div/index' => .div,
    'div/usage' => .appearance,
    'div/interaction' => .events,
    'scroll/virtual' || 'scroll/viewport' || 'scroll/table' => .virtual,
    'div/engines' || 'div/performance' || 'scroll/performance' => .performance,
    _ when page.startsWith('event/') => .events,
    _ when page.startsWith('scroll/') => .scroll,
    _ => switch (page.split('/').last) {
      'index' => .start,
      'basics' ||
      'button' ||
      'button-group' ||
      'controls' ||
      'slider' ||
      'switch' => .controls,
      'input' || 'form' || 'forms' || 'editable' => .forms,
      'choices' || 'pickers' || 'selection' => .pickers,
      'list' || 'data' || 'table' => .data,
      'navigation' => .navigation,
      'menus' || 'overlays' || 'popup' => .menus,
      'status' || 'feedback' || 'activity_indicator' => .feedback,
      'preview' => .appearance,
      'desktop' => .desktop,
      _ => .more,
    },
  };
}

typedef _Item = ({String id, String name});

/// Keep each platform's expansion state and scroll offset across tab changes.
class _GalleryHome extends HookWidget {
  const _GalleryHome();

  @override
  Widget build(BuildContext context) {
    final selected = useState(_Platform.core);
    final search = useState('');
    final expanded = useState({
      for (final tab in _Platform.values) (tab, _Topic.start),
      (_Platform.core, _Topic.div),
      (_Platform.ios, _Topic.controls),
      (_Platform.ios, _Topic.feedback),
    });
    final tab = selected.value;
    final query = search.value.trim().toLowerCase();
    final groups = <_Topic, List<_Item>>{};
    var count = 0;
    for (final entry in exampleIndex) {
      final group = entry.preview.group;
      if (_Platform.of(group) != tab) continue;
      final name = entry.preview.name ?? entry.id;
      final topic = _Topic.of(entry.page);
      final terms = '$name ${entry.id} $group ${topic.title}';
      if (query.isNotEmpty && !terms.toLowerCase().contains(query)) continue;
      (groups[topic] ??= []).add((id: entry.id, name: name));
      count++;
    }
    final topics = _Topic.values.where(groups.containsKey).toList();
    final dark = Div.of(context).isDark;
    final accent = dark
        ? Color.lerp(tab.color, const .new(0xffffffff), .55)!
        : tab.color;

    Widget buildCard(BuildContext context, int index) {
      final topic = topics[index];
      final key = (tab, topic);
      final open = expanded.value.contains(key);
      void toggle() {
        final next = {...expanded.value};
        if (!next.add(key)) next.remove(key);
        expanded.value = next;
      }

      return _TopicCard(
        key: ValueKey(key),
        topic: topic,
        items: groups[topic]!,
        accent: accent,
        open: query.isNotEmpty || open,
        toggle: query.isEmpty ? toggle : null,
      );
    }

    final cards = Scroll(
      key: query.isEmpty ? PageStorageKey(tab) : ValueKey(query),
      keepOffset: query.isEmpty,
      padding: const .fromLTRB(16, 12, 16, 20),
      children: [
        VirtualMasonry.builder(
          minCrossAxisExtent: 330,
          spacing: 12,
          itemCount: topics.length,
          itemBuilder: buildCard,
        ),
      ],
    );

    return Scaffold(
      style: .new(
        bgColor: dark ? const .new(0xff14161a) : const .new(0xfff3f5f8),
        vars: {ThemeType.primary: accent},
      ),
      appBar: M2AppBar(
        leading: Padding(
          padding: const .symmetric(horizontal: 12),
          child: Icon(tab.icon),
        ),
        title: tab == .core ? 'Core widgets' : tab.label,
        themeData: .new(
          elevation: 0,
          scrolledUnderElevation: 0,
          style: .new(bgColor: tab.color, color: const .new(0xffffffff)),
        ),
        actions: [
          Div(
            style: const .new(
              padding: .symmetric(horizontal: 16),
              fontSize: 14,
            ),
            child: '$count ${count == 1 ? 'example' : 'examples'}',
          ),
        ],
      ),
      body: Center(
        child: SizedBox(
          width: 1120,
          child: Column(
            children: [
              Padding(
                padding: const .fromLTRB(16, 16, 16, 4),
                child: M2Input(
                  modelValue: search,
                  prefixIcon: Icons.search,
                  placeholder: 'Search ${tab.label} examples',
                  clearable: true,
                ),
              ),
              Expanded(
                child: topics.isEmpty
                    ? const Center(child: Div(child: 'No matching examples'))
                    : cards,
              ),
            ],
          ),
        ),
      ),
      footer: M2BottomTabBar(
        selectedIndex: tab.index,
        children: [
          for (final platform in _Platform.values)
            .new(icon: platform.icon, label: platform.label),
        ],
        onChanged: (i) {
          if (i == tab.index) return;
          FocusScope.of(context).unfocus();
          search.value = '';
          selected.value = _Platform.values[i];
        },
      ),
    );
  }
}

/// Closed cards keep just the summary; preview widgets are built only on navigation.
class const _TopicCard({
  super.key,
  required final _Topic topic,
  required final List<_Item> items,
  required final Color accent,
  required final bool open,
  required final VoidCallback? toggle,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Card(
    variant: .flat,
    style: .new(borderRadius: .circular(16)),
    child: Column(
      mainAxisSize: .min,
      children: [
        M2ListTile(
          leading: Div(
            style: .new(
              width: 36,
              height: 36,
              alignment: .center,
              borderRadius: .circular(10),
              bgColor: accent.withValues(alpha: .10),
            ),
            child: Icon(topic.icon, color: accent, size: 21),
          ),
          title: Div(
            style: const .new(fontWeight: .w600),
            child: topic.title,
          ),
          trailing: Row(
            mainAxisSize: .min,
            spacing: 6,
            children: [
              Div(
                style: .new(fontSize: 14, color: accent),
                child: '${items.length}',
              ),
              if (toggle != null)
                Icon(open ? Icons.expand_less : Icons.expand_more, size: 20),
            ],
          ),
          onTap: toggle == null ? null : (_) => toggle!(),
        ),
        if (open) ...[
          const M2Divider(size: 1),
          for (final item in items)
            M2ListTile(
              title: item.name,
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: (_) => Navigator.pushNamed(context, '/${item.id}'),
            ),
        ],
      ],
    ),
  );
}
