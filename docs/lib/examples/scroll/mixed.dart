import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, VirtualPadding;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollMixed({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return Scroll.virtual(
      segments: [
        const SectionTitle(label: 'Field notes'),
        VirtualPadding(
          padding: const .symmetric(vertical: 12),
          child: VirtualList.builder(
            itemCount: 30,
            spacing: 6,
            itemBuilder: (context, i) => FieldNote(index: i),
          ),
        ),
        const SectionFooter(label: 'The end'),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Place a fixed title before the virtual list.
class const SectionTitle({super.key, required final String label})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      fontSize: 18,
      fontWeight: .w600,
      padding: .all(12),
      color: .new(0xff155951),
      bgColor: .new(0xffd8f5ed),
    ),
    child: label,
  );
}

/// Let the row height follow the length of the note.
class const FieldNote({super.key, required final int index})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      color: .new(0xff205694),
      bgColor: .new(0xffecf6ff),
      padding: .all(12),
    ),
    child: index.isEven
        ? 'Page ${index + 1} - One idea.'
        : 'Page ${index + 1} - A question.\nThis note takes more space, so the next one starts further down.',
  );
}

/// Place a fixed footer after the virtual list.
class const SectionFooter({super.key, required final String label})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      height: 40,
      alignment: .center,
      color: .new(0xff155951),
      bgColor: .new(0xffd8f5ed),
    ),
    child: label,
  );
}
// #endregion implementation
