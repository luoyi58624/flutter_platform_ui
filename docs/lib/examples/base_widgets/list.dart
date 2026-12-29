import 'package:core_widgets/base_widgets.dart' show Card, ListGroup, ListTile;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Plain card and list items.
class const BaseListExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final active = useState(0);

    return Card(
      child: ListGroup(
        children: [
          for (final (i, title) in ['Inbox', 'Later', 'Sent'].indexed)
            ListTile(
              title: title,
              trailing: i == active.value ? 'Open' : null,
              selected: i == active.value,
              onTap: (_) => active.value = i,
            ),
        ],
      ),
    );
    // #endregion usage
  }
}
