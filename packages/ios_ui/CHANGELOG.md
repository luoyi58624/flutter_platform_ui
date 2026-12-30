## 0.0.1

- 新增可越界滑选的页内标签，正文按需保活，窄屏自动让出横向手势用于滚动标题。
- 修正玻璃分段偏心起手跨中线时的停顿和跳动；底栏与分段可分别配置越界跟随，松手才提交。
- 增加条形与环形进度、图文标签、空状态、顶部可撤销横幅和避让键盘的轻提示。
- 补充可直接入栈的居中对话框与底部模态路由。确认框支持自定义操作，复用弹出表面和长列表滑选。
- 实现锚定命令菜单、可交互气泡、提示与自适应工具栏；工具组支持跟手滑选和窄屏收纳。
- 添加双向侧滑操作、可中断的折叠行、徽章与方向感知的分隔线和导航箭头。
- 日期滚轮支持年月、时间和日期时间；新增时钟、计时器、月历、级联滚轮和三种确认式选择字段。
- 新增复选、单选、滑动与长按连发步进器，以及接入模型、校验和重置的表单与输入行。
- 新增可折叠大标题、Sliver 下拉刷新与可长按拖动的滚动条，支持按进度显露活动指示器。
- 新增应用入口、动态主题、页面脚手架、双向边缘返回与按需创建的多标签路由栈。
- 新增 `CupertinoSheet` 与 `CupertinoSheetRoute<T>`，面板支持双档吸附、后页缩放、列表接续拖动和关闭拦截。
- 新增 `CupertinoComponents` 和 `CupertinoVersion`，支持 iOS 18 与 iOS 26 两套外观。
- 提供 `CupertinoButton` 和 `CupertinoButton.filled`，复用基础按钮的事件、焦点和语义。
- 新增 `CupertinoSwitch`、`CupertinoSlider`、`CupertinoSegmentedControl` 和 `CupertinoActivityIndicator`，支持运行时切换两套外观。
- 新增 `CupertinoTextField`、`CupertinoSearchTextField`、`CupertinoNavigationBar`、`CupertinoTabBar` 和 `CupertinoActionSheet`，提供编辑、搜索、页面导航和底部操作菜单。
- 新增日期和单列滚轮选择器、确认对话框、长按上下文菜单，以及由 `CupertinoListSection` 和 `CupertinoListTile` 组成的设置列表。
- 修复滚轮吸附中再次按住会提前提交、中断后续拖动的问题，支持鼠标拖动并避免嵌套页面重复滚动。
- 分段、iOS 26 底栏、操作菜单和确认框接入滑选；玻璃指示器、开关和滑块支持跟手高光、拉伸与回弹。
