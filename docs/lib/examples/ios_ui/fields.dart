import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div, Icon;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Rename a list and search its places.
@Preview(name: 'Edit and search', group: 'iOS', size: .new(640, 352))
Widget iosFields() => const IosStartExample(version: .ios26, child: _Places());

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosFields()));
}

class _Places extends HookWidget {
  const _Places();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final title = useState('Weekend in Kyoto');
    final query = useState('');
    final places = ['Bamboo grove', 'River walk', 'Tea garden'];
    final matches = places
        .where(
          (place) =>
              place.toLowerCase().contains(query.value.trim().toLowerCase()),
        )
        .toList();
    return SizedBox(
      width: 324,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Input(
            modelValue: title,
            placeholder: 'List name',
            themeData: IosInputThemeData(
              clearable: true,
              clearButtonLabel: 'Clear name',
            ),
            maxLength: 28,
          ),
          Input(
            inputConfiguration: const .new(
              inputAction: .search,
              autocorrect: false,
            ),
            modelValue: query,
            placeholder: 'Search places',
            themeData: IosInputThemeData(clearButtonLabel: 'Clear search'),
          ),
          _Results(
            name: title.value.trim().isEmpty ? 'Untitled' : title.value,
            matches: matches,
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

/// Reserve the results area so filtering keeps both editors in place.
class _Results extends StatelessWidget {
  const _Results({required this.name, required this.matches});

  final String name;
  final List<String> matches;

  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      width: '100%',
      minHeight: 138,
      padding: .all(14),
      borderRadius: .circular(18),
      bgColor: Div.of(context).cardColor,
      iconColor: Div.of(context).primary,
      iconSize: 16,
    ),
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        Div(
          style: const .new(
            fontWeight: .w600,
            maxLines: 1,
            textOverflow: .ellipsis,
          ),
          child: name,
        ),
        if (matches.isEmpty) const Div(child: 'No places found'),
        for (final place in matches)
          Row(
            spacing: 8,
            children: [
              const Icon.svg(
                '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5">'
                '<path d="M8 15S2.8 9.6 2.8 6a5.2 5.2 0 1 1 10.4 0C13.2 9.6 8 15 8 15Z"/>'
                '<circle cx="8" cy="6" r="1.7"/></svg>',
              ),
              Flexible(child: Div(child: place)),
            ],
          ),
      ],
    ),
  );
}
