import 'package:core_widgets/cores.dart'
    show Div, NestedScroll, NestedScrollParent, Scroll, ScrollDeltaSource;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollNested({super.key}) extends StatefulWidget {
  @override
  State<ScrollNested> createState() => _NestedState();
}

class _NestedState extends State<ScrollNested> {
  final header = _Header();

  @override
  void dispose() {
    header.height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      ValueListenableBuilder(
        valueListenable: header.height,
        builder: (context, height, _) => Div(
          style: .new(
            height: height,
            alignment: .center,
            bgColor: const .new(0xff087565),
            color: const .new(0xffffffff),
          ),
          child: 'Title',
        ),
      ),
      Expanded(
        child: NestedScroll(
          parent: header,
          child: Scroll(
            children: [
              for (var i = 1; i <= 20; i++)
                Div(
                  style: .new(
                    height: 40,
                    alignment: .center,
                    color: const .new(0xff155951),
                    bgColor: i.isOdd
                        ? const .new(0xfff2fbf9)
                        : const .new(0xffd8f5ed),
                  ),
                  child: 'Row $i',
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

// #region header
class _Header extends NestedScrollParent {
  final height = ValueNotifier(88.0);

  @override
  Axis get nestedScrollAxis => .vertical;

  // An upward drag is negative; a downward wheel delta is positive.
  double _change(double delta, ScrollDeltaSource source) {
    final dy = source == .pointerScroll ? -delta : delta;
    return (height.value + dy).clamp(36.0, 88.0) - height.value;
  }

  @override
  bool canConsumeNestedPreScroll(double delta, ScrollDeltaSource source) =>
      _change(delta, source) != 0;

  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    final used = _change(delta, source);
    height.value += used;
    return source == .pointerScroll ? -used : used;
  }
}
// #endregion header
