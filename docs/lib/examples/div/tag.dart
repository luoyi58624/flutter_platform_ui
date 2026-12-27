import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

/// 订单列表中的配送状态标签。
class DeliveryTag extends StatelessWidget {
  const DeliveryTag({super.key});

  @override
  Widget build(BuildContext context) {
    return const Div(
      style: Style(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        borderRadius: BorderRadius.all(Radius.circular(6)),
        bgColor: Color(0xffdcf5eb),
        color: Color(0xff09644f),
        fontWeight: FontWeight.w600,
      ),
      child: '已送达',
    );
  }
}
