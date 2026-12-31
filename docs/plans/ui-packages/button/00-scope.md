# Button：正式修改之前，先把能改与不能改的内容对齐

**状态：只完成示例、只读调查和设计验证。没有批准修改任何正式库。** 写这份文件、做过实验、获得测试通过，都不等于获得迁移授权。看见本页的下一次会话先核对用户最新要求和实际工作区，不得把“建议”当“决定”。

## 1. 哪些是用户已经给出的依据

| 用户原意或原话 | 可以据此做什么 | 不能自行推断什么 |
| --- | --- | --- |
| “我不要继承 Div，将按钮做成有状态组件，内部构造 Div” | 公共 Button 是 StatefulWidget，State 组合真实 Div | 不能把旧 Button 改名后再公开一个继承 Div 的平行按钮 |
| “你要补充 onTap” | 保留便捷回调，让显式 event.onTap 优先 | 不新增 onPressed、命令分发器或额外的点击监听层 |
| “Button 的 createState，可以访问 PlatformComponents.instance 构造的按钮 State” | 固定调用形状；工厂只创建 State | 不是组件树中用 Provider 按需替换 Widget；不是重写 createElement |
| “直接在 state 里面读不行吗”及用户对 mobile.dart 的改动 | 品牌内部直接读取类型化配置；工厂不转发配置 | 不能给每个 State 增加一份版本、波纹、主题等配置副本 |
| “一个 app 就一种设计语言” | 在 main 中初始化，正式应用固定实现 | 不是按当前设备自动挑库；也不是把深色、高对比度和文本缩放固定死 |
| “key 别指定在 WidgetsApp 中了，放局部吧” | 只允许演示页预览区因切换而重挂 | 之前同意重挂 App 的决定已被取代，不要重新引入应用级刷新 |
| “ButtonThemeData 还有啥用？” | 查明消费者，列明替换成本 | 提问不等于同意删除主题、生成文件、变量或 ButtonGroup 的行为 |
| “你有阅读所有组件？” | 把组件、依赖和三端差异作为判断依据 | 组件目录不是授权改造清单；静态扫描不能说成手工逐行审完 |
| “不要私自改我期望的东西” | 发现要求冲突，直接指出、列出最小选择并等决定 | 不能为让迁移继续而新增公开类型、换掉预期的 API 或删测试 |

## 2. 先给用户看的调用代码

业务代码不传平台、不传 context、不传平台 Key。希望验证的最小调用是：

```dart
Button(onTap: (_) => save(), child: '保存')
```

公共 Button 中的分派只有这一行：

```dart
@override
ButtonState createState() => PlatformComponents.instance.createButtonState();
```

品牌对象中的工厂只有这一行，以 Android 为例：

```dart
@override
AndroidButtonState createButtonState() => .new();
```

对照运行中的 [示例 Button](../../../../example/lib/src/pages/platform_button/button.dart)、[桌面](../../../../example/lib/src/pages/platform_button/desktop.dart)、[移动](../../../../example/lib/src/pages/platform_button/mobile.dart)、[局部切换](../../../../example/lib/src/pages/platform_button/index.dart)。普通重建只更新 widget，计数变化不许换 State。不要把示例的 Desktop/Mobile 当成成品包的类名。

**没有确认的地方先空着，而不是猜。** 例如正式库在 main 中究竟写 `Components.instance = …` 还是 `PlatformComponents.instance = …`、是否维持旧品牌入口、旧的蓝色基础样式是否保留，都要在改正式代码前确认。见第 5 节。

## 3. 改动上限，不是要求全部创建

| 层 | 已有能力 | 候选改动上限 | 不能顺手做的事 |
| --- | --- | --- | --- |
| Core | Components、App、ComponentProvider、Div、事件和语义 | 首选 0 个新类型，不引入 Base | 不把 Button 搬进 cores，不让 Core import Base，不增加全局刷新、注册表或监听 |
| Base | Button、ButtonElement、ButtonFactory、ButtonThemeData、wrapEvent、wrapSemantics | Button 改为 StatefulWidget；一个可直接实例化的 ButtonState；至多一个用户示例已有的 PlatformComponents 类型入口，需确认 | 不加 ButtonTarget、CoreButtonState、ButtonOptions、适配器、协议树、公共 mixin、额外 Loader 或另一份全局可写实例 |
| Android | AndroidComponents、AndroidButton、现有波纹和外观算法 | 一个本品牌 State；旧的控件参数留在品牌内部 | 不为普通 Button 新增 type、variant、loading、minTapHeight、ripple；不改波纹曲线和 shader |
| iOS | CupertinoComponents、CupertinoButton、已有私有 State 与 GlassSurface | 优先迁移原 State，不保留两个并行的玻璃实现 | 不把玻璃、指针光源、filled 和路由行为放进 Base |
| Windows | WinComponents、WinButton、ControlSkin、两份样式缓存 | 一个本品牌 State；保持 primary 在品牌侧 | 不把默认命令、快捷键、窗口、强调色缓存塞进 ButtonState |
| 其他控件 | 已有表单、绑定、分组、手势、浮层、布局与编辑模型 | 第一批没有新增工厂方法 | 不照搬 Button 模式到所有 Widget；不为对齐数量给各端造对应名称 |

约束同样适用于私有代码。把未批准的类型加下划线、把多层参数转发改成 typedef、把代理藏在扩展里，都不算简化。若确实需要新抽象，先展示两个不同的实际调用点、各自的重复代码、不新增类型的方案及其明确缺陷。由用户选择，不先写进正式库。

## 4. 为什么不能直接从示例复制到正式库

1. **语言层面的冲突**：同一个 Button 不可能既继承 StatefulWidget 又保留“是 Div”的子类型关系。多处 `withRipple()` 接收者是旧 Button，不是任意 Widget。必须先决定怎么迁移这些调用。
2. **依赖方向**：[导入测试](../../../../packages/core_widgets/test/imports_test.dart#L316) 禁止 Core 定义 Button 或反向引用 Base。原生 Components 的返回值不能直接写成 Base 的 ButtonState。改目录和删断言不是解决方案。
3. **旧平台控件内部已有 Button**：一旦公共 Button 自动分派，品牌实现若再构建公共 Button 会递归。先画出“公共入口”和“显式入口”各自到最终 Div 的调用链。
4. **已有用户代码把 Button 当布局和交互底座**：Tag 的关闭键、Table 的展开列、Android 的独立图标热区、iOS 清除键和 Windows 导航项都不是一个“普通保存按钮”。把这些地方统一套品牌外观会改变尺寸、焦点顺序和事件冒泡。
5. **跨端预设不同**：旧 Base 的显式 style 整份替换，品牌通常先算背景/文字对比度和控件状态，再合并覆盖。改成单一 `widget.style ?? defaultStyle` 并不保留三端行为。
6. **首次读取就锁定**：Core 的 Components.instance 会在未初始化时设置默认值。静态初始化中提前读取可能让 main 的赋值抛错；检查顶级变量、静态字段和测试入口，不能新增生产 reset。
7. **全局安装不等于局部安装**：[六组真实控件试验](05-probe.md)中，只使用全局 App 时，两个 iOS 版本的 CupertinoButton 都抛错；再包相同实例的局部 Provider 才能挂载。调整这条读取路径前要保留“确实没安装 iOS”的错误检查，也要核查单独读取预设的玻璃透镜。

## 5. 开工之前要得到哪些具体答案

| 需要决定 | 建议（不是用户决定） | 影响；不同意时怎么停 |
| --- | --- | --- |
| 正式应用初始化和类型入口 | Core 的 Components.instance 是唯一存储；Base 的 PlatformComponents 只提供类型视图，三端现有类继承它 | 若要求 Core 直接返回 Base ButtonState，先解决依赖方向。未确认就不改 Components 或导出 |
| 纯 Base 默认外观 | 第一次迁移保留现有默认色、block、semanticLabel 和显式样式替换行为；示例仍无外观 | 若希望正式 Base 彻底无外观，列出依赖默认蓝色的页面和测试另行评审 |
| 旧品牌接口 | 先对照 AndroidButton、CupertinoButton.filled、WinButton(primary: …) 的真实调用，决定是仅迁移 Button 还是全面替换旧声明 | 保留时不能有两份行为；删除时先逐一给出专用参数的替代写法和外部迁移方案，不自行补参数 |
| 兼容性破坏 | 明确接受 Button 不再是 Div、旧 ButtonFactory / ButtonElement 的迁移范围和版本边界 | 不能同时承诺所有旧扩展原样编译。未经同意不删除旧接口、不强改调用者 |
| ButtonThemeData | 单独议题，先不删 | 如要求删除，需输入框、弹窗、分组和局部覆盖的完整对照；不能和换 State 混在一次提交 |
| 本次范围 | 每次提交必须可独立编译验证；必须同改的直接依赖先列出，不留中间断点 | 提及全平台是要求调查影响，不是允许批量替换 286 个 Widget 类 |

## 6. 下个会话如何开始

1. 先读本页、[行为对照](02-families.md)、[实际调用](03-button-uses.md)、[按平台迁移与验收](04-migration.md)，再看 [原方案](../platform-button.md) 中的示例和历史。原方案与用户最新要求冲突时，以用户最新要求为准。
2. 看 `git status --short --branch`、`git log -5 --oneline`、`git diff --stat 267bdf94 -- packages` 和本轮将触及的文件。不能把未提交内容当作自己的工作，也不能用本页旧快照覆盖新实现。
3. 报告这次要交付的**一条调用路径**，列出确切路径、拟改公开签名、新增/移除的名字、用户确认记录及现有失败。没有清晰范围时，只允许核实与原型验证。
4. 用户确认后，先写能暴露旧缺陷的测试，记录预期失败，再改实现。运行相关子集，底层改动最后跑全量。不能用取消旧断言、统一改 finder、放宽语义或截图容差来制造绿色结果。
5. 发现新增公共概念、跨包额外依赖、额外文件、改变默认外观、触及其他平台未列出的行为或测试基线异常，先停。把真实冲突与两个最小选项交给用户，不默默扩大改造。
6. 交付时只提交当次范围，更新本页最后一节：修改了什么、验证了什么、未验证什么、剩余风险、下一步。恢复分支 `f01b9632` 只作历史对照，不合入、不整文件复制。

## 7. 已完成和下一步

- 已完成：`dd510b00` 示范只重挂局部预览。此前 5 项按钮测试、3 项快捷键变体通过；两个独立类型验证只覆盖分派与生命周期。
- 已完成：`267bdf94` 记录第一版方案；本目录补充按定义归属的清单、使用点核查和行为约束。
- 已完成：[实际挂载试验](05-probe.md)逐个跑了 Android M2/M3、iOS 18/26、Windows 7/10 的全局与局部安装对照。两个预期报错的用例不算目标效果已实现。
- 未完成：任何正式库迁移、三端实机/画面验证、完整性能比较和全量回归。主入口的提案尚未获准。
- **下一步不是创建类**：先让用户确认第 5 节涉及的范围。如果只要求分析某个控件，就只针对那个控件完成比较，不启动批量改造。
