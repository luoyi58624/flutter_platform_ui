import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, VirtualPadding;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollMixed({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scroll.virtual(
    segments: [
      const Div(
        style: .new(
          fontSize: 18,
          fontWeight: .w600,
          padding: .all(12),
          color: .new(0xff155951),
          bgColor: .new(0xffd8f5ed),
        ),
        child: 'Field notes',
      ),
      VirtualPadding(
        padding: const .symmetric(vertical: 12),
        child: VirtualList.builder(
          itemCount: 30,
          spacing: 6,
          itemBuilder: (context, i) => Div(
            style: const .new(
              color: .new(0xff205694),
              bgColor: .new(0xffecf6ff),
              padding: .all(12),
            ),
            child: i.isEven
                ? 'Page ${i + 1} - One idea.'
                : 'Page ${i + 1} - A question.\nThis note takes more space, so the next one starts further down.',
          ),
        ),
      ),
      const Div(
        style: .new(
          height: 40,
          alignment: .center,
          color: .new(0xff155951),
          bgColor: .new(0xffd8f5ed),
        ),
        child: 'The end',
      ),
    ],
  );
}
