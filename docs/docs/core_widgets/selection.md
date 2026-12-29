# DocsSelection 文本选中

## 跨段选择 · 跳过分隔文字

从首段拖到票号，比较普通文本、`userSelect: .none` 和 `.all`。长按按段选中。

<flutter-preview name="selectionText" expanded>

<<< @/../lib/examples/cores/selection.dart

</flutter-preview>

## 虚拟列表 · 全选、复制、清除

点 All，再滚动列表。全选针对已挂载的段落，不会一次构建全文。

<flutter-preview name="selectionDocument">

<<< @/../lib/examples/cores/document.dart

</flutter-preview>

## BoxSelection 对象框选（实验性）

用鼠标拖出矩形，按住 Ctrl 或 Command 增减选中项，按 Esc 清空。

<flutter-preview name="selectionBox">

<<< @/../lib/examples/cores/box.dart

</flutter-preview>

需要插入、替换或撤销文字？看 [Editable](./editable)。
