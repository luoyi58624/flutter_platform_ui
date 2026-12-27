import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 盒子不变，只替换里面的内容。
class ContentExample extends StatelessWidget {
  const ContentExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['文字', '混排', '分两行'], (index) {
        final Object content = switch (index) {
          0 => '还剩 3 张票',
          1 => const [
            '还剩 ',
            Text(
              '3',
              style: Style(
                fontSize: 26,
                fontWeight: .bold,
                color: Color(0xffbb4c1f),
              ),
            ),
            ' 张票',
          ],
          _ => const Column(
            mainAxisSize: .min,
            children: [
              Div(child: '剩余票数'),
              Div(
                style: Style(fontSize: 22, fontWeight: .bold),
                child: '3 张',
              ),
            ],
          ),
        };
        return Div(
          style: Style(
            width: 210,
            height: 82,
            alignment: Alignment.center,
            bgColor: const Color(0xffffefd9),
            color: const Color(0xff69401a),
            borderRadius: BorderRadius.circular(12),
          ),
          child: content,
        );
      });
}
