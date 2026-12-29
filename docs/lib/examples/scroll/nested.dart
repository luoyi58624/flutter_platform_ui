import 'package:core_widgets/cores.dart'
    show Div, NestedScroll, NestedScrollParent, Scroll, ScrollDeltaSource;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show
        HookBuilder,
        useValueListenable,
        HookWidget,
        useValueNotifier,
        useMemoized;

/// Nested scrolling.
@Preview(name: 'Nested scrolling', group: 'Scroll', size: .new(640, 306))
Widget scrollNested() => const ScrollNested();

class const ScrollNested({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final height = useValueNotifier(88.0);
    final header = useMemoized(() => _Header(height), [height]);

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        HookBuilder(
          builder: (_) => Div(
            style: .new(
              height: useValueListenable(height),
              alignment: .center,
              bgColor: const .new(0xff087565),
              color: const .new(0xffffffff),
            ),
            child: 'Title',
          ),
        ),
        // #region usage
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
        // #endregion usage
      ],
    );
  }
}

// #region header
class _Header extends NestedScrollParent {
  _Header(this.height);

  final ValueNotifier<double> height;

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
