import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 只改允许的行数，同一段文字就能用作列表标题或摘要。
class OverflowExample extends StatelessWidget {
  const OverflowExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['一行', '两行', '全文'], (
    index,
  ) {
    return Div(
      style: Style(
        width: 264,
        padding: const EdgeInsets.all(14),
        borderRadius: BorderRadius.circular(12),
        bgColor: const Color(0xffebeff8),
        color: const Color(0xff253358),
        fontSize: 15,
        maxLines: index == 2 ? null : index + 1,
        textOverflow: index == 2 ? TextOverflow.clip : TextOverflow.ellipsis,
      ),
      child:
          '今晚八点，天台放映《海边的夏天》。'
          '带上一件薄外套，露天座位有点凉。'
          '下雨就改到一楼小剧场。',
    );
  });
}
