import 'package:core_widgets/base_widgets.dart'
    show Button, LoadingWidget, Skeleton;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep loaded content under a skeleton.
class const BaseSkeletonExample({super.key}) extends StatefulWidget {
  @override
  State<BaseSkeletonExample> createState() => _BaseSkeletonExampleState();
}

class _BaseSkeletonExampleState extends State<BaseSkeletonExample> {
  bool busy = false;
  Future<void> reload() async {
    setState(() => busy = true);
    await Future<void>.delayed(const .new(milliseconds: 1200));
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        SizedBox(
          height: 98,
          child: Center(
            child: Skeleton(
              avatar: true,
              rows: 2,
              loading: busy,
              color: const .new(0xffcad8eb),
              child: Row(
                spacing: 14,
                children: [
                  Div(
                    style: .new(
                      width: 42,
                      height: 42,
                      borderRadius: .circular(21),
                      alignment: .center,
                      bgColor: const .new(0xff285ac9),
                      color: const .new(0xffffffff),
                    ),
                    child: 'JL',
                  ),
                  const Expanded(child: Div(child: 'Jo Lee\nProduct design')),
                ],
              ),
            ),
          ),
        ),
        Button(
          disabled: busy,
          onTap: (_) => reload(),
          child: Row(
            mainAxisSize: .min,
            spacing: 10,
            children: [
              LoadingWidget(
                enabled: busy,
                duration: const .new(milliseconds: 700),
                child: const Div(style: .new(fontSize: 22), child: '+'),
              ),
              Div(child: busy ? 'Loading...' : 'Reload'),
            ],
          ),
        ),
      ],
    ),
  );
}
