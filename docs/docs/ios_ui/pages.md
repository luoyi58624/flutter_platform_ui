# IosPageView 与分页指示器

用手指向左翻动海报，圆点随页面一起移动。再按住圆点，向上移到海报上，横向拖选后松手。圆点先预览目标页，松手才翻页。用鼠标时，直接点击目标圆点，按住一个圆点拖到另一个不会换页。

<flutter-preview name="iosPages" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/pages.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/pages.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 分页视口

- `IosPageView.builder` 按索引创建页面。已有页面列表时传 `itemCount: pages.length` 和 `itemBuilder: (_, i) => pages[i]`。需要同时限定宽高，例如放在页面正文或 `Expanded` 中。
- 传入 `PageDriver` 可调用 `jumpToPage`、`animateToPage`，并读取分数页码 `page`。控制器由创建方释放。需要指定初始页时传入 `PageDriver(initialPage: 2)`。
- 外部滚动最接近的页码发生变化时通知 `onPageChanged`。开启 `overlayPageControl` 时圆点浮在页面底部，`showPageControl: false` 隐藏它；切换这些选项不会重建分页视口。

## 独立使用 IosPageControl

用 `numberOfPages` 指定总页数，用从 0 开始的 `currentPage` 标记当前页。还可传入 `progress` 让圆点跟随连续的翻页进度。

- 圆点继承当前文字色，最多展示 7 个点，两侧的小点表示还有更多页。沿同一方向拖到栏外可继续选择，系统取消不提交。
- `backgroundStyle` 可选 `.automatic`、`.always` 和 `.never`。默认滑选期间显示底板。只有一页时默认隐藏。
- 左右键遵循阅读方向，Home 与 End 跳到首尾。用 `semanticLabel` 和 `pageLabel` 自定义读屏文字。
