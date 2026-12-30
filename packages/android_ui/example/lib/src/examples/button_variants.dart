import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 对照按钮变体与语义颜色。
class ButtonVariantsExample extends StatelessWidget {
  const ButtonVariantsExample({super.key});

  @override
  Widget build(BuildContext context) => const MyCard(title: '外观与语义色', child: _Variants());
}

class _Variants extends StatefulWidget {
  const _Variants();

  @override
  State<_Variants> createState() => _VariantsState();
}

class _VariantsState extends State<_Variants> {
  final _variant = ValueNotifier<ComponentVariant?>(.outline);
  static const _colors = {
    ThemeType.primary: '主色',
    ThemeType.secondary: '次要',
    ThemeType.success: '成功',
    ThemeType.info: '信息',
    ThemeType.warning: '警告',
    ThemeType.error: '错误',
  };

  @override
  void dispose() {
    _variant.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m3 = (ComponentProvider.of(context) as AndroidComponents).version == .m3;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 16,
      children: [
        AndroidRadioGroup<ComponentVariant>(
          required: true,
          modelValue: _variant,
          child: Wrap(
            spacing: MediaQuery.sizeOf(context).width < 420 ? 4 : 16,
            children: [
              AndroidRadio<ComponentVariant>(value: .base, label: m3 ? '填充' : '投影'),
              AndroidRadio<ComponentVariant>(value: .flat, label: m3 ? '色调' : '平面'),
              const AndroidRadio<ComponentVariant>(value: .outline, label: '描边'),
              const AndroidRadio<ComponentVariant>(key: Key('text-option'), value: .text, label: '文字'),
            ],
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _variant,
          builder: (_, variant, _) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              AndroidButton(
                variant: variant!,
                onTap: (_) => AndroidToast.show(context, '默认'),
                child: m3 && variant == .base ? '浮起' : '默认',
              ),
              for (final entry in _colors.entries)
                AndroidButton(
                  type: entry.key,
                  variant: variant,
                  onTap: (_) => AndroidToast.show(context, entry.value),
                  child: entry.value,
                ),
              AndroidButton(disabled: true, variant: variant, child: '禁用'),
            ],
          ),
        ),
      ],
    );
  }
}
