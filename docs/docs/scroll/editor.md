# 编辑器：长行与换行

横向滚到行尾并编辑，再切换到 Wrap，刚才的修改会保留。

<flutter-preview name="scrollEditor" expanded>

::: code-group

<<< @/../lib/examples/scroll/editor.dart#usage [Usage]

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/scroll/editor.dart [Full example]

:::

</flutter-preview>

## 自动换行 {#wrap}

Long 关闭 `softWrap`，允许横向溢出，适合日志和代码；Wrap 按可用宽度折行。两者都用纵向滚动，不用自由二维拖动。

## 两条轴独立控制 {#drivers}

通过编辑器的 `GlobalKey` 读取正文的 `scrollState`。点 Line start 只把 X 坐标归零，纵向位置保持不变。

::: code-group

```dart [Usage]
SizedBox(
  height: 208,
  child: LogEditor(
    text: [
      for (var i = 1; i <= 100; i++)
        'Line $i: Build complete. Review the output before publishing.',
    ].join('\n'),
  ),
)
```

```dart [Implementation]
import 'package:core_widgets/cores.dart' show Div, Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized;

/// Scroll long lines without losing the vertical reading position.
class const LogEditor({super.key, required final String text})
    extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final editor = useMemoized(GlobalKey<EditableState>.new);

    return Column(
      children: [
        Div(
          event: .new(onTap: (_) => editor.currentState?.scrollState?.scrollTo(x: 0)),
          child: 'Line start',
        ),
        Expanded(
          child: Editable(
            key: editor,
            initialText: text,
            softWrap: false,
          ),
        ),
      ],
    );
  }
}
```

:::

[选区、替换与撤销](../core_widgets/editable)
