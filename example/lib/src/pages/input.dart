import 'package:base_ui/base_ui.dart';

import 'example_page.dart';

/// 单行、密码、多行输入与双向绑定的数字输入示例。
class InputPage extends StatefulWidget {
  const InputPage({super.key});

  @override
  State<InputPage> createState() => _InputPageState();
}

class _InputPageState extends State<InputPage> {
  final _people = ValueNotifier<num?>(4);
  final _budget = ValueNotifier<num?>(48.5);

  @override
  void dispose() {
    _people.dispose();
    _budget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '输入框',
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Scroll.single(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(
          child: SizedBox(
            width: 520,
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 20,
              children: [
                _field('活动名称', const Input(placeholder: '例如：周末骑行', maxLength: 24)),
                _field('报名口令', const Input(placeholder: '输入后以圆点显示', obscureText: true)),
                Wrap(
                  spacing: 24,
                  runSpacing: 20,
                  children: [
                    _field('参加人数', InputNumber(modelValue: _people, min: 1, max: 50, stepStrictly: true, unit: '人')),
                    _field('人均预算', InputNumber(modelValue: _budget, min: 0, step: .5, precision: 2, unit: '元')),
                  ],
                ),
                ListenableBuilder(
                  listenable: Listenable.merge([_people, _budget]),
                  builder: (context, _) {
                    final people = _people.value;
                    final budget = _budget.value;
                    final total = people == null || budget == null ? '—' : '¥${(people * budget).toStringAsFixed(2)}';
                    return Div(
                      style: const Style(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                        bgColor: Color(0xffedf3ff),
                        color: Color(0xff2756ae),
                        fontWeight: .w600,
                      ),
                      child: Row(
                        mainAxisAlignment: .spaceBetween,
                        children: [
                          const Div(child: '预算合计'),
                          Flexible(child: Div(child: total)),
                        ],
                      ),
                    );
                  },
                ),
                _field('活动备注', const Input.textarea(placeholder: '填写集合地点和注意事项…', minLine: 3, maxLine: 6)),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _field(String label, Widget input) => Column(
    crossAxisAlignment: .start,
    spacing: 8,
    children: [
      Div(
        style: const Style(fontSize: 14, fontWeight: .w600),
        child: label,
      ),
      input,
    ],
  );
}
