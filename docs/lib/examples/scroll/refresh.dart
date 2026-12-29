import 'package:core_widgets/cores.dart'
    show ComponentProvider, Div, Refresher, Scroll;
import 'package:core_widgets/flutter_widgets.dart';

import 'action.dart';

class const ScrollRefresh({super.key}) extends StatefulWidget {
  @override
  State<ScrollRefresh> createState() => _RefreshState();
}

class _RefreshState extends State<ScrollRefresh> {
  late Refresher refresher;
  int count = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Share one refresher between the button and list.
    refresher = ComponentProvider.of(context).refresherBuilder(context);
  }

  Future<void> update() async {
    await Future<void>.delayed(const .new(milliseconds: 600));
    if (mounted) setState(() => count++);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Jump(label: 'Refresh', run: refresher.show),
      SizedBox(
        height: 176,
        child: Scroll(
          refresher: refresher,
          onRefresh: update,
          spacing: 6,
          children: [
            for (var i = 0; i <= count; i++)
              Div(
                style: const .new(
                  height: 48,
                  alignment: .center,
                  bgColor: .new(0xffd8f5ed),
                  color: .new(0xff086457),
                ),
                child: i == count ? 'First post' : 'New post ${count - i}',
              ),
          ],
        ),
      ),
    ],
  );
}
