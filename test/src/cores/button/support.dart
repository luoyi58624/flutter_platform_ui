import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class ButtonComponents extends ElComponents {
  const ButtonComponents(this.compact);
  final bool compact;

  @override
  ElStyle Function(BuildContext, ElIconButton) get iconButtonStyleBuilder =>
      (_, _) => ElStyle(width: compact ? 24 : 44);

  @override
  ElStyle Function(BuildContext, {required bool icon, required bool selectable, required bool selected})
  get buttonGroupStyleBuilder =>
      (_, {required icon, required selectable, required selected}) => ElStyle(minHeight: compact ? 24 : 44);
}

final buttonSurface = find.byWidgetPredicate((w) => w is ElView && w.semantics?.properties.button == true);

Widget buttons(
  Widget child, {
  ElComponents components = const ButtonComponents(false),
  TextDirection direction = .ltr,
}) => Directionality(
  textDirection: direction,
  child: ElComponentProvider(components: components, child: child),
);
