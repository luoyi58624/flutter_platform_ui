# 编辑器：长行与换行

横向滚到行尾并编辑，再切换到 Wrap，刚才的修改会保留。

<flutter-preview name="scrollEditor" expanded>

::: code-group

<<< @/../lib/examples/scroll/editor.dart [Editor]

<<< @/../lib/examples/picker.dart [Picker]

:::

</flutter-preview>

## 自动换行 {#wrap}

Long 关闭 `softWrap`，适合日志和代码；Wrap 按可用宽度折行。

## 两条轴独立控制 {#drivers}

点 Line start 只重置横向位置。

```dart
import 'package:core_widgets/cores.dart' show Div, Editable, ScrollDriver;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

class const LogEditor({super.key, required final String text})
    extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final x = useMemoized(ScrollDriver.new);
    final y = useMemoized(ScrollDriver.new);
    useEffect(() => x.dispose, [x]);
    useEffect(() => y.dispose, [y]);

    return Column(
      children: [
        Div(
          event: .new(onTap: (_) => x.jumpTo(0)),
          child: 'Line start',
        ),
        Expanded(
          child: Editable(
            initialText: text,
            softWrap: false,
            horizontalScrollController: x,
            verticalScrollController: y,
          ),
        ),
      ],
    );
  }
}
```

[选区、替换与撤销](../core_widgets/editable)
