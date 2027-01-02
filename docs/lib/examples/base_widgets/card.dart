import 'package:core_widgets/base_widgets.dart'
    show
        Card,
        Divider,
        GroupBox,
        ListGroup,
        ListTile,
        GroupBoxThemeData,
        Tokens;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Group settings with dividers and selected rows.
@Preview(
  name: 'Group settings with dividers and selected rows',
  group: 'Base widgets',
  size: .new(640, 336),
)
Widget baseCard() => const CoreExample(child: BaseCardExample());

/// Group settings with dividers and selected rows.
class const BaseCardExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final current = useState('Daily');

    return SizedBox(
      width: 348,
      child: SettingsCard(
        title: 'Digest',
        children: [
          for (final name in ['Daily', 'Weekly', 'Monthly'])
            ListTile(
              title: name,
              subtitle: name == 'Daily' ? 'At 9 am' : null,
              trailing: name == current.value ? 'On' : null,
              selected: name == current.value,
              disabled: name == 'Monthly',
              onTap: (_) => current.value = name,
            ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Give a group of tiles one surface and shared state styles.
class const SettingsCard({
  super.key,
  required final String title,
  required final List<Widget> children,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Card(
    style: .new(
      bgColor: const .new(0xfff2f6fc),
      color: const .new(0xff273e5f),
      padding: const .all(14),
      borderRadius: .circular(14),
    ),
    child: GroupBox(
      title: title,
      style: const .new(
        vars: {
          Tokens.groupBox: GroupBoxThemeData(
            titleStyle: .new(fontWeight: .w700, fontSize: 17),
            contentStyle: .new(padding: .only(top: 10)),
          ),
        },
      ),
      child: ListGroup(
        divider: const Padding(
          padding: .symmetric(horizontal: 8),
          child: Divider(color: .new(0xffd8e2ef)),
        ),
        itemStyle: .new(
          minHeight: 46,
          padding: const .symmetric(horizontal: 10),
          borderRadius: .circular(8),
          onHover: const .new(bgColor: .new(0xffe6ecf4)),
          onSelected: const .new(
            bgColor: .new(0xffd7e6ff),
            color: .new(0xff174ea6),
          ),
          onDisabled: const .new(opacity: .45),
        ),
        children: children,
      ),
    ),
  );
}
// #endregion implementation
