import 'package:core_widgets/base_widgets.dart' show Card, ListGroup, ListTile;
import 'package:core_widgets/flutter_widgets.dart';

/// Plain card and list items.
class const BaseListExample({super.key}) extends StatefulWidget {
  @override
  State<BaseListExample> createState() => _BaseListExampleState();
}

class _BaseListExampleState extends State<BaseListExample> {
  int active = 0;

  @override
  Widget build(BuildContext context) => Card(
    child: ListGroup(
      children: [
        for (final (i, title) in ['Inbox', 'Later', 'Sent'].indexed)
          ListTile(
            title: title,
            trailing: i == active ? 'Open' : null,
            selected: i == active,
            onTap: (_) => setState(() => active = i),
          ),
      ],
    ),
  );
}
