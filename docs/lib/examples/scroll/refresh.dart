import 'package:core_widgets/cores.dart' show Div, RefreshController, Scroll;
import 'package:core_widgets/flutter_widgets.dart';

import 'action.dart';

class const ScrollRefresh({super.key}) extends StatefulWidget {
  @override
  State<ScrollRefresh> createState() => _RefreshState();
}

class _RefreshState extends State<ScrollRefresh> {
  final refresh = RefreshController();
  int count = 0;

  Future<void> update() async {
    await Future<void>.delayed(const .new(milliseconds: 600));
    if (mounted) setState(() => count++);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Jump(label: '刷新', run: refresh.show),
      SizedBox(
        height: 176,
        child: Scroll(
          refreshController: refresh,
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
                child: i == count ? '第一条消息' : '新消息 ${count - i}',
              ),
          ],
        ),
      ),
    ],
  );
}
