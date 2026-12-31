import 'dart:async';

import 'package:win_example/src/ui.dart';

import 'session.dart';

/// 只在显示时间变化时更新时钟所在的子树，不让桌面和应用按秒重建。
class const ShellClock({super.key, required final Widget Function(DateTime time) builder, final bool seconds = false})
    extends StatefulWidget {
  static const days = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
  static String two(int i) => i.toString().padLeft(2, '0');
  static String time(DateTime value, {bool seconds = false, bool hour24 = true}) {
    final hour = hour24 ? two(value.hour) : '${value.hour < 12 ? '上午' : '下午'} ${(value.hour + 11) % 12 + 1}';
    return '$hour:${two(value.minute)}${seconds ? ':${two(value.second)}' : ''}';
  }

  static String date(DateTime value, {String separator = '/'}) => [value.year, value.month, value.day].join(separator);
  static String longDate(DateTime value) => '${value.year}年${value.month}月${value.day}日  ${days[value.weekday - 1]}';
  @override
  State<ShellClock> createState() => _ShellClockState();
}

class _ShellClockState extends State<ShellClock> {
  Timer? timer;
  late DateTime current;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(ShellClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seconds != widget.seconds) _update();
  }

  void _update() {
    timer?.cancel();
    final session = DesktopSession.of(context);
    current = session.localNow;
    final ms = widget.seconds ? 1000 : 60000;
    final delay = ms - current.millisecondsSinceEpoch % ms + 8;
    timer = Timer(Duration(milliseconds: delay), () {
      if (mounted) setState(_update);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(current);
}
