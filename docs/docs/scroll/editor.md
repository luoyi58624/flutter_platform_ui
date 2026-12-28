# 编辑器：长行与换行

把光标放在第一行，按 End 去行尾，再按 Home 回到行首。输入几个字，切换到“自动换行”，刚写的内容还在。试着上下滚几行，比较同一段文字占用的高度。

<flutter-preview name="scrollEditor" expanded>

::: code-group

<<< @/../lib/examples/scroll/editor.dart [可编辑的长行]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

## 什么时候需要横向滚动？ {#wrap}

| 内容 | 配置 | 滚动方式 |
| --- | --- | --- |
| 邮件、笔记 | `softWrap: true` | 长行折到下一行，主要上下滚动 |
| 代码、日志 | `softWrap: false` | 每个换行符才开始新的一行，可以横向看行尾 |
| 单行输入框 | `maxLine: 1` | 只沿横向移动，不是多行双轴模式 |

`Editable` 的多行模式已经有自己的滚动视口。外面只需给它合适的宽高，不必再包 `Scroll.single` 或 `TwoAxisScroll`。否则外层只能移动整个编辑器，无法代替编辑器把光标滚到正确的位置。

## 两条轴独立控制 {#drivers}

下面是一个带“回到行首”按钮的写法。它只把画面移到左边，**不移动插入点**。如果你下次在视口外的光标处打字，编辑器会再次把光标带回可见区域。

```dart
import 'package:core_widgets/cores.dart' show Div, Editable, ScrollDriver;
import 'package:core_widgets/flutter_widgets.dart';

class const LogEditor({super.key, required final String text})
    extends StatefulWidget {
  @override
  State<LogEditor> createState() => _LogEditorState();
}

class _LogEditorState extends State<LogEditor> {
  final x = ScrollDriver();
  final y = ScrollDriver();

  @override
  void dispose() {
    x.dispose();
    y.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Div(
        event: .new(onTap: (_) => x.jumpTo(0)),
        child: '回到行首',
      ),
      Expanded(
        child: Editable(
          initialText: widget.text,
          softWrap: false,
          horizontalScrollController: x,
          verticalScrollController: y,
        ),
      ),
    ],
  );
}
```

- `initialText` 是初始内容，不要把每次重建当成一次文本重置。示例在同一位置切换换行方式，没有销毁编辑状态。
- `softWrap: true` 时，多行编辑器不需要横向位置。异步回调中读取 `x.offset` 前先检查 `x.attached`。
- 编辑器按需排版行。遇到更长的行，横向范围可能扩大；不要在第一帧就把 `maxScrollExtent` 当成整份文档的最终宽度。
- `cacheExtent` 控制可见区附近预留的行范围，单位为逻辑像素。`scrollbars: false` 只关闭滚动条，不禁用滚动和光标定位。

想自己排一组只读的宽行？看[双轴滚动](./two-axis)。如果需要固定列，继续看[表格](./table)。
