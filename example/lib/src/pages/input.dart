import 'package:core_widgets/base_widgets.dart' show Button, Input, InputNumber, InputNumberState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 单行、密码、多行输入与双向绑定的数字输入示例。
class InputPage extends StatefulWidget {
  const InputPage({super.key});

  @override
  State<InputPage> createState() => _InputPageState();
}

class _InputPageState extends State<InputPage> {
  static const _frame = Style(
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: Border.all(borderColor: Color(0xffd4dce9)),
    borderRadius: BorderRadius.all(Radius.circular(10)),
    onFocusWithin: Style(border: Border.all(borderColor: Color(0xff2861dd))),
  );
  static const _hint = Style(color: Color(0xff8290a6));
  static const _numberStyle = Style(textAlign: .center);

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
      child: Scroll(
        children: [
          Padding(
            padding: const .symmetric(horizontal: 20, vertical: 24),
            child: Center(
              child: SizedBox(
                width: 520,
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 20,
                  children: [
                    _field(
                      '活动名称',
                      const Input(
                        style: _frame,
                        themeData: .new(placeholderStyle: _hint),
                        placeholder: '例如：周末骑行',
                        maxLength: 24,
                      ),
                    ),
                    _field(
                      '报名口令',
                      const Input(
                        style: _frame,
                        themeData: .new(placeholderStyle: _hint),
                        placeholder: '输入后以圆点显示',
                        obscureText: true,
                      ),
                    ),
                    Wrap(
                      spacing: 24,
                      runSpacing: 20,
                      children: [
                        _field(
                          '参加人数',
                          _stepper(
                            _people,
                            (key) => InputNumber(
                              key: key,
                              modelValue: _people,
                              style: _numberStyle,
                              min: 1,
                              max: 50,
                              stepStrictly: true,
                              unit: '人',
                            ),
                          ),
                        ),
                        _field(
                          '人均预算',
                          _stepper(
                            _budget,
                            (key) => InputNumber(
                              key: key,
                              modelValue: _budget,
                              style: _numberStyle,
                              min: 0,
                              step: .5,
                              precision: 2,
                              unit: '元',
                            ),
                          ),
                        ),
                      ],
                    ),
                    ListenableBuilder(
                      listenable: .merge([_people, _budget]),
                      builder: (context, _) {
                        final people = _people.value;
                        final budget = _budget.value;
                        final total = people == null || budget == null
                            ? '—'
                            : '¥${(people * budget).toStringAsFixed(2)}';
                        return Div(
                          style: const .new(
                            padding: .symmetric(horizontal: 14, vertical: 12),
                            borderRadius: .all(Radius.circular(10)),
                            bgColor: .new(0xffedf3ff),
                            color: .new(0xff2756ae),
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
                    _field(
                      '活动备注',
                      const Input.textarea(
                        style: _frame,
                        themeData: .new(placeholderStyle: _hint),
                        placeholder: '填写集合地点和注意事项…',
                        minLine: 3,
                        maxLine: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// 步进按钮由页面组合，和输入框共享焦点区域，不接管数字解析和边界判断。
  Widget _stepper(ValueNotifier<num?> model, Widget Function(Key) input) {
    final key = GlobalObjectKey<InputNumberState>(model);
    Widget button(int delta) => ValueListenableBuilder(
      valueListenable: model,
      builder: (context, _, _) => Button(
        disabled: (delta > 0 ? key.currentState?.canIncrease : key.currentState?.canDecrease) == false,
        semanticLabel: delta > 0 ? '增加' : '减少',
        onTap: (_) => key.currentState?.stepBy(delta),
        style: const Style(
          width: 40,
          height: 40,
          fontSize: 20,
          color: Color(0xff2756ae),
          cursor: SystemMouseCursors.click,
          onTap: Style(bgColor: Color(0xffedf3ff)),
          onDisabled: Style(opacity: .4),
        ),
        child: delta > 0 ? '+' : '−',
      ),
    );
    return KeepFocusScope(
      child: Div(
        style: _frame.copyWith(width: 196, padding: EdgeInsets.zero),
        child: Row(
          children: [
            button(-1),
            Expanded(child: input(key)),
            button(1),
          ],
        ),
      ),
    );
  }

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
