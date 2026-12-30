import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 邀请函排版：单选对齐、多选样式和纵向字号命令编辑同一个标题。
class ButtonGroupExample extends StatefulWidget {
  const ButtonGroupExample({super.key});

  @override
  State<ButtonGroupExample> createState() => _ButtonGroupExampleState();
}

enum _Format { bold, italic, underline }

class _ButtonGroupExampleState extends State<ButtonGroupExample> {
  static const _initialSize = 24, _minSize = 16, _maxSize = 28;
  static const _initialFormat = [_Format.bold];
  final _alignment = ValueNotifier<TextAlign?>(.center);
  final _formats = ValueNotifier(_initialFormat);
  final _size = ValueNotifier(_initialSize);
  late final _appearance = Listenable.merge([_alignment, _formats, _size]);

  @override
  void dispose() {
    _alignment.dispose();
    _formats.dispose();
    _size.dispose();
    super.dispose();
  }

  void _reset() {
    _alignment.value = .center;
    _formats.value = _initialFormat;
    _size.value = _initialSize;
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '邀请函排版',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 16,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: ListenableBuilder(listenable: _appearance, builder: _preview),
            ),
            ValueListenableBuilder<int>(valueListenable: _size, builder: _sizeButtons),
          ],
        ),
        const AndroidDivider(),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth >= 600 ? (box.maxWidth - 24) / 2 : box.maxWidth;
            Widget field(String name, Widget group) => SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 8,
                children: [
                  Div(child: name),
                  group,
                ],
              ),
            );
            return Wrap(
              spacing: 24,
              runSpacing: 16,
              children: [
                field(
                  '标题对齐',
                  AndroidButtonGroup<TextAlign>.single(
                    block: true,
                    modelValue: _alignment,
                    items: const [
                      ButtonGroupItem(value: TextAlign.left, child: '居左'),
                      ButtonGroupItem(value: TextAlign.center, child: '居中'),
                      ButtonGroupItem(value: TextAlign.right, child: '居右'),
                    ],
                  ),
                ),
                field(
                  '文字样式',
                  AndroidButtonGroup<_Format>.multi(
                    block: true,
                    modelValues: _formats,
                    items: const [
                      ButtonGroupItem(value: _Format.bold, child: Icons.format_bold, semanticLabel: '粗体'),
                      ButtonGroupItem(value: _Format.italic, child: Icons.format_italic, semanticLabel: '斜体'),
                      ButtonGroupItem(value: _Format.underline, child: Icons.format_underlined, semanticLabel: '下划线'),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        Wrap(
          alignment: .spaceBetween,
          crossAxisAlignment: .center,
          spacing: 12,
          children: [
            ValueListenableBuilder<int>(valueListenable: _size, builder: (_, size, _) => Text('字号 $size')),
            AndroidButton(
              key: const Key('reset-invitation'),
              type: .primary,
              variant: .text,
              onTap: (_) => _reset(),
              child: '恢复默认',
            ),
          ],
        ),
      ],
    ),
  );

  /// 按钮只在边界禁用；即使一帧内连续触发，字号也不能越界。
  Widget _sizeButtons(BuildContext context, int size, Widget? child) => AndroidButtonGroup<int>(
    axis: .vertical,
    itemStyle: const Style(minHeight: 44),
    items: [
      for (final delta in [2, -2])
        ButtonGroupItem(
          value: delta,
          child: delta > 0 ? Icons.add : Icons.remove,
          semanticLabel: delta > 0 ? '放大标题' : '缩小标题',
          disabled: delta > 0 ? size == _maxSize : size == _minSize,
          onPressed: () => _size.value = (_size.value + delta).clamp(_minSize, _maxSize),
        ),
    ],
  );

  Widget _preview(BuildContext context, Widget? child) {
    final accent = Div.of(context).primary;
    final formats = _formats.value;
    return Div(
      style: Style(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        borderRadius: .circular(6),
        bgColor: accent.withValues(alpha: .07),
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          Text(
            '春日市集',
            key: const Key('invitation-title'),
            style: .new(
              fontSize: _size.value.toDouble(),
              fontWeight: formats.contains(_Format.bold) ? .bold : .normal,
              fontStyle: formats.contains(_Format.italic) ? .italic : .normal,
              textDecorationLine: formats.contains(_Format.underline) ? .underline : .none,
              color: accent,
              textAlign: _alignment.value,
            ),
          ),
          const Text(
            '4 月 12 日',
            style: .new(textAlign: .center, direction: .ltr),
          ),
        ],
      ),
    );
  }
}
