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
    // 预设变化时重新取一次，按钮和列表始终使用同一实例。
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
      Jump(label: '刷新', run: refresher.show),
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
                child: i == count ? '第一条消息' : '新消息 ${count - i}',
              ),
          ],
        ),
      ),
    ],
  );
}
