import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 包裹试算：整公斤计费，单价按半元调节，运费允许手动输入到分。
class InputNumberExample extends StatefulWidget {
  const InputNumberExample({super.key});

  @override
  State<InputNumberExample> createState() => _InputNumberExampleState();
}

class _InputNumberExampleState extends State<InputNumberExample> {
  final _weight = ValueNotifier<num?>(2);
  final _price = ValueNotifier<num?>(48.5);
  final _delivery = ValueNotifier<num?>(8);
  late final _amounts = Listenable.merge([_weight, _price, _delivery]);
  Key _order = UniqueKey();

  void _reset() {
    _weight.value = 2;
    _price.value = 48.5;
    _delivery.value = 8;
    // 重置代表新一轮试算。同值赋给模型也要丢弃上一单的候选和撤销历史。
    setState(() => _order = UniqueKey());
  }

  @override
  void dispose() {
    _weight.dispose();
    _price.dispose();
    _delivery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '订单试算',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 16,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 600;
            Widget field(String label, AndroidInputNumber input) => SizedBox(
              width: wide ? (box.maxWidth - 32) / 3 : box.maxWidth,
              child: Column(
                crossAxisAlignment: .start,
                spacing: 8,
                children: [
                  Div(child: label),
                  input,
                ],
              ),
            );
            return Wrap(
              key: _order,
              spacing: 16,
              runSpacing: 16,
              children: [
                field(
                  '重量 · 1–3 公斤',
                  AndroidInputNumber(modelValue: _weight, min: 1, max: 3, stepStrictly: true, unit: 'kg'),
                ),
                field(
                  '每公斤单价 · 步长 0.5',
                  AndroidInputNumber(modelValue: _price, min: 0, step: .5, precision: 2, unit: '元'),
                ),
                field(
                  '运费',
                  AndroidInputNumber(
                    modelValue: _delivery,
                    block: true,
                    controls: false,
                    min: 0,
                    step: .01,
                    precision: 2,
                    unit: '元',
                    placeholder: '输入运费',
                    themeData: const .new(filled: true, compact: true),
                  ),
                ),
              ],
            );
          },
        ),
        const AndroidDivider(),
        ListenableBuilder(
          listenable: _amounts,
          builder: (context, _) {
            final total = _weight.value == null || _price.value == null || _delivery.value == null
                ? '—'
                : '¥${(_weight.value! * _price.value! + _delivery.value!).toStringAsFixed(2)}';
            return Wrap(
              alignment: .spaceBetween,
              crossAxisAlignment: .center,
              spacing: 12,
              children: [
                Div(
                  style: Style(fontSize: 18, fontWeight: .w600, color: Div.of(context).primary),
                  child: '合计 $total',
                ),
                AndroidButton(variant: .text, type: .primary, onTap: (_) => _reset(), child: '重置'),
              ],
            );
          },
        ),
      ],
    ),
  );
}
