# 从一个 Div 读起

```dart
const tile = Div(style: .new(width: 100, height: 100));
```

第一个断点放在 [createBox](style.dart)，不是 `RenderDiv.attach`。此时 Flutter 已经把 Element 放到树上，能读到祖先和环境，但渲染对象还没创建。

## 1. 首挂：先算再建

1. [DivElement.mount](element.dart) 先连接最近的父 Div。直接嵌套时复用传入的 parent，否则沿 Element 树查一次。`super.mount` 调用 `Div.createRenderObject`，由这个节点执行 `createBox`。
2. [style.dart](style.dart) 收集有效声明和状态位。普通声明不订阅明暗或断点。`_evaluate` 把父级**当前帧**和本级输入交给 [StyleEngin.evaluate](../style/engin/engin.dart)。普通更新复用父级引用，不重新查找。
3. 没有父级覆盖、局部选项或变量的固定宽高、底色，在 [StyleSpec._readDefaults](../style/engin/spec.dart) 第一次直接构造结果。再用同一份声明可复用结果。与是否用 `const` 无关的是**功能正确性**；身份缓存只影响工作量。
4. 没有入场或关键帧就把目标原样交给 [`_DivBox`](box.dart)。它是唯一的 `RenderDiv` 子类实例，不是外面再包一层。首帧不走旧帧差异比较。`mount` 返回后才按需要接入事件、焦点与内容，普通空盒到此结束。
5. [performLayout](../render/render.dart) 在实际约束下确定尺寸。把父约束改成最大 80，目标宽度仍是 100，盒子可以只有 80。`auto` 也只在布局中得到使用值。

## 2. 更新：谁变了就找谁

| 来源 | 入口 | 要验证的事 |
| --- | --- | --- |
| 新 Widget、明暗、断点、换父 | [syncWidget → updateInputs](style.dart) | 合并受控位、声明、环境。禁用先用旧回调取消输入；回调重入时新批次优先。 |
| 指针、键盘、焦点 | [box.dart](box.dart) → [input.dart](input.dart)、[focus/binding.dart](../focus/binding.dart) | 只需要悬停时用 MouseTracker；只有匹配路径变化才重新求值。隐式焦点语义只在有焦点来源的节点上记录，组件盒补齐声明未指定的项。 |
| 父样式 | [inheritance.dart](inheritance.dart) | 只连最近的逻辑父级；单子不建集合。显式覆盖截断传播，解除覆盖读父级最新帧。只变变量且没有变体变量时，在当前帧合并，不重新求值；仅已有时间线时调用 `inheritVars`。 |
| 过渡、入场、关键帧 | [timeline.dart](timeline.dart) | 目标与当前帧分开。目标变化时由时间线同步尚未完成的 `auto` 测量；时钟回调只写采样字段，不重新解析声明。 |
| 内容 | [content.dart](content.dart)、[text/binding.dart](../text/binding.dart) | 标量换字可以原地更新；组件、行内占位和文本环境由 Element 管理。 |
| 提交 | [`_commit`](style.dart) → [commitFrame](../render/frame.dart) | 同一份字段差异传给渲染层处理本地刷新。节点向读者和未遮挡的后代传播当前帧。 |

### 换父和卸载

- [暂时离树再挂载](element.dart)：同一帧、同一视图换父时，盒子的 `detach` / `attach` 保留在途输入。退订最后一个按压读者不会中断业务点击。
- [样式继承](inheritance.dart)：`deactivate` 断开父边，`activate` 连接新位置的最近 Div。中间的普通 Widget 不转发样式，RenderObject 父链不参与级联。
- 直接嵌套的 Div 之间不插入 Widget。进入普通 Flutter 子树时才提供共享的[离树退订](../style/internal/state/build_lifetime.dart)，动态增减 Focus 时用稳定的键保留子树。
- [永久卸载](element.dart)：释放焦点，由 [input.dart](input.dart) 解绑反馈并同步取消，最后清理时间线和订阅。

## 3. 应用应该拿哪个入口？

- 后代取最近逻辑宿主：`Div.of(context).element`。自身的 `GlobalKey.currentContext` 已经是该节点，不要再向上找。拿到命中对象用 `DivElement.from(target)`，手工盒子返回 null。
- 直接读取 `currentStyle`、`targetStyle`、`pressed` 等不订阅。需要逐帧通知用 `styleChanges`；构建期只读一个变量或状态，优先 `Div.of(context).getVar<int>(#gap)`、`hasTap` 等。
- 需要的只是声明计算、事件或盒模型？分别看[样式引擎](../style/engin/README.md)、[事件引擎](../event/README.md)、[手工渲染](../render/README.md)。它们都不用创建 DivElement。

## 4. 对照测试

[公开节点和首帧](../../../../../test/src/cores/div/element/public_api_test.dart) · [逻辑继承和换父](../../../../../test/src/cores/div/element/inheritance_test.dart) · [输入重入](../../../../../test/src/cores/div/element/inputs_test.dart) · [两轴 auto](../../../../../test/src/cores/div/style/internal/animation/snapshot_test.dart) · [不经过 Div 的真实交互](../../../../../test/src/cores/div/render/independent_test.dart) · [传递依赖](../../../../../test/imports_test.dart)
