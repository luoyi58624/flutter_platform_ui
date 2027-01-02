import 'package:core_widgets/base_widgets.dart'
    show Divider, ListGroup, ListTile, Scaffold;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'package:ios_ui/ios_ui.dart' show IosComponents;
import 'package:win_ui/win_ui.dart' show WinComponents;

import 'examples/ios_ui/text_selection.dart' show noteComponents;
import 'preview.g.dart';

/// Build only the selected example when opening a gallery route.
class ExampleGallery extends StatelessWidget {
  const ExampleGallery({super.key});

  // Keep the catalog preset off the preview body. Style variables merge by
  // field, so an Android ancestor would supply borders to iOS buttons.
  static final _catalogStyle = const AndroidComponents().style.merge(
    const .new(vars: {ThemeType.primary: Color(0xff087565)}),
  );

  /// Each standalone example chooses its own implementation in main. The
  /// catalog opens one example at a time and mirrors that choice for previews.
  static Components componentsFor(String id) {
    final entry = exampleIndex.singleWhere((entry) => entry.id == id);
    return switch (entry.preview.group) {
      'Material 2' => const AndroidComponents(),
      'Material 3' => const AndroidComponents(version: .m3),
      'iOS' when id == 'iosTextSelection' => noteComponents,
      'iOS' when id == 'iosStart' || id == 'iosButtons' =>
        const IosComponents(),
      'iOS' => const IosComponents(version: .ios26),
      'Windows' => const WinComponents(labels: .english),
      _ => const Components(),
    };
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    title: 'Flutter Platform UI',
    color: const .new(0xff087565),
    supportedLocales: const [.new('en', 'US')],
    localizationsDelegates: AndroidComponents.localizationsDelegates,
    pageRouteBuilder: <T>(settings, builder) {
      final route = PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      );
      final name = settings.name;
      if (name == '/') {
        Components.instance = const AndroidComponents();
      } else if (name != null) {
        Components.instance = componentsFor(name.substring(1));
        // A replacement page has already installed its own preset.
        route.popped.then((_) {
          if (route.navigator?.canPop() == false) {
            Components.instance = const AndroidComponents();
          }
        });
      }
      return route;
    },
    routes: {
      '/': (_) => Div(style: _catalogStyle, child: const _GalleryHome()),
      for (final entry in exampleIndex)
        '/${entry.id}': (_) => Div(
          style: componentsFor(entry.id).style,
          child: Scaffold(
            appBar: AppBar.buildToolbar(title: entry.preview.name ?? entry.id),
            body: entry.build(),
          ),
        ),
    },
  );
}

/// Keep the platform colors local to the catalog, never the example routes.
enum _Platform {
  core('Core', Icons.layers, .new(0xff087565)),
  material('Android', Icons.android, .new(0xff6750a4)),
  ios('iOS', Icons.apple, .new(0xff0066cc)),
  windows('Windows', Icons.window, .new(0xff00658d));

  const _Platform(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  static _Platform of(String group) => switch (group) {
    'Material 2' || 'Material 3' => .material,
    'iOS' => .ios,
    'Windows' => .windows,
    _ => .core,
  };
}

/// Group related documentation pages, not individual preview IDs.
enum _Topic {
  start('Getting started'),
  div('Div'),
  appearance('Styling & motion'),
  events('Events'),
  scroll('Scrolling'),
  virtual('Virtual layouts'),
  performance('Rendering & performance'),
  controls('Buttons & controls'),
  forms('Inputs & forms'),
  editing('Editable'),
  pickers('Selection & pickers'),
  data('Lists & data'),
  tables('Table'),
  navigation('Navigation'),
  menus('Menus & overlays'),
  feedback('Status & feedback'),
  desktop('Desktop & windows'),
  more('More examples');

  const _Topic(this.title);
  final String title;

  static _Topic of(String page) => switch (page) {
    'div/index' => .div,
    'div/usage' => .appearance,
    'div/interaction' => .events,
    'scroll/virtual' || 'scroll/viewport' || 'scroll/table' => .virtual,
    'div/engines' || 'div/performance' || 'scroll/performance' => .performance,
    'ios_ui/scroll_view' => .scroll,
    'ios_ui/range_slider' => .controls,
    'ios_ui/text_selection' => .editing,
    'ios_ui/calendar' ||
    'ios_ui/choice' ||
    'ios_ui/color_picker' ||
    'ios_ui/date_picker' ||
    'ios_ui/picker' ||
    'ios_ui/picker_field' ||
    'ios_ui/time_picker' => .pickers,
    'ios_ui/list_section' || 'ios_ui/swipe_actions' => .data,
    'ios_ui/app' ||
    'ios_ui/pages' ||
    'ios_ui/split_view' ||
    'ios_ui/tabs' ||
    'ios_ui/toolbar' => .navigation,
    'ios_ui/alert_dialog' ||
    'ios_ui/context_menu' ||
    'ios_ui/menu' ||
    'ios_ui/popup_route' ||
    'ios_ui/sheet' => .menus,
    'ios_ui/progress' => .feedback,
    _ when page.startsWith('event/') => .events,
    _ when page.startsWith('scroll/') => .scroll,
    _ when page.startsWith('core_widgets/editable') => .editing,
    _ when page.startsWith('core_widgets/base_widgets/table') => .tables,
    _ => switch (page.split('/').last) {
      'index' => .start,
      'basics' ||
      'button' ||
      'button-group' ||
      'controls' ||
      'slider' ||
      'switch' => .controls,
      'input' || 'fields' || 'form' || 'forms' => .forms,
      'choices' || 'pickers' || 'selection' => .pickers,
      'list' || 'data' || 'table' => .data,
      'navigation' => .navigation,
      'menus' || 'overlays' || 'popup' || 'action_sheet' => .menus,
      'status' || 'feedback' || 'activity_indicator' => .feedback,
      'preview' => .appearance,
      'desktop' => .desktop,
      _ => .more,
    },
  };
}

typedef _Item = ({String id, String name});

/// Keep each platform's scroll position separate from search results.
class _GalleryHome extends HookWidget {
  const _GalleryHome();

  @override
  Widget build(BuildContext context) {
    final selected = useState(_Platform.core);
    final search = useState('');
    final tab = selected.value;
    final query = search.value.trim().toLowerCase();
    final groups = <_Topic, List<_Item>>{};
    var count = 0;
    for (final entry in exampleIndex) {
      final group = entry.preview.group;
      if (_Platform.of(group) != tab) continue;
      final name = entry.preview.name ?? entry.id;
      final topic = _Topic.of(entry.page);
      if (query.isNotEmpty) {
        final page = entry.page.split('/').last.replaceAll('_', ' ');
        final terms = '$name ${entry.id} $group ${topic.title} $page';
        if (!terms.toLowerCase().contains(query)) continue;
      }
      (groups[topic] ??= []).add((id: entry.id, name: name));
      count++;
    }
    final dark = Div.of(context).isDark;
    final accent = dark
        ? Color.lerp(tab.color, const .new(0xffffffff), .55)!
        : tab.color;

    Widget buildGroups(BuildContext context, BoxConstraints constraints) =>
        Scroll(
          key: query.isEmpty ? PageStorageKey(tab) : ValueKey(query),
          keepOffset: query.isEmpty,
          padding: const .all(16),
          spacing: 16,
          children: [
            for (final topic in _Topic.values)
              if (groups[topic] case final items?)
                _ExampleGroup(items, wide: constraints.maxWidth >= 560),
          ],
        );

    return Scaffold(
      style: .new(
        bgColor: dark ? const .new(0xff14161a) : const .new(0xffeeeeee),
        vars: {ThemeType.primary: accent},
      ),
      appBar: AppBar.buildToolbar(
        leading: Padding(
          padding: const .symmetric(horizontal: 12),
          child: Icon(tab.icon),
        ),
        title: tab == .core ? 'Core widgets' : tab.label,
        style: .new(
          bgColor: tab.color,
          color: const .new(0xffffffff),
          vars: {
            Tokens.appBar: const AndroidAppBarThemeData(
              elevation: 0,
              scrolledUnderElevation: 0,
            ),
          },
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
          width: 640,
          child: Column(
            children: [
              Padding(
                padding: const .fromLTRB(16, 16, 16, 0),
                child: Input(
                  modelValue: search,
                  themeData: AndroidInputThemeData(
                    prefix: Icons.search,
                    clearable: true,
                  ),
                  placeholder: 'Search ${tab.label} examples',
                ),
              ),
              Expanded(
                child: groups.isEmpty
                    ? const Center(child: Div(child: 'No matching examples'))
                    : LayoutBuilder(builder: buildGroups),
              ),
            ],
          ),
        ),
      ),
      footer: BottomTabBar(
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

/// Settings-style groups, with the preview ID as secondary text on wide screens.
class const _ExampleGroup(final List<_Item> items, {required final bool wide})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final secondary = theme.isDark
        ? const Color(0xffb1b5bf)
        : const Color(0xff626874);
    return Div(
      style: .new(
        bgColor: theme.cardColor,
        borderRadius: .circular(16),
        clipBehavior: .hardEdge,
      ),
      child: ListGroup(
        spacing: 12,
        divider: Padding(
          padding: const .symmetric(horizontal: 16),
          child: Divider(
            thickness: .5,
            color: theme.isDark
                ? const .new(0xff47474a)
                : const .new(0xffe0e0e0),
          ),
        ),
        itemStyle: .new(
          padding: const .all(16),
          fontSize: 15,
          fontWeight: .w500,
          cursor: SystemMouseCursors.click,
          onHover: .new(bgColor: theme.textColor.withValues(alpha: .04)),
          onFocusVisible: .new(bgColor: theme.primary.withValues(alpha: .12)),
          onTap: .new(bgColor: theme.textColor.withValues(alpha: .1)),
          transition: MediaQuery.disableAnimationsOf(context)
              ? const []
              : const [.field(.bgColor, .new(milliseconds: 150))],
        ),
        children: [
          for (final item in items)
            ListTile(
              title: Div(
                semantics: .new(label: item.name),
                child: item.name,
              ),
              trailing: Row(
                mainAxisSize: .min,
                spacing: 12,
                children: [
                  if (wide)
                    Div(
                      style: .new(
                        maxWidth: 256,
                        fontSize: 14,
                        fontWeight: .w400,
                        color: secondary,
                        maxLines: 1,
                        textOverflow: .ellipsis,
                      ),
                      child: item.id,
                    ),
                  Icon(Icons.chevron_right, size: 20, color: secondary),
                ],
              ),
              onTap: (_) => Navigator.pushNamed(context, '/${item.id}'),
            ),
        ],
      ),
    );
  }
}
