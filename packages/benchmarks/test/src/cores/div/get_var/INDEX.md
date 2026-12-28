# Div.getVar：按键索引、内存与 Flutter 注入对照

> **历史版本的实验记录。** 表中的 `setter` 对应当时的写入入口；现在从 [DivElement](../../../../../../core_widgets/lib/src/cores/div/element/style.dart) 提交，帧外基准走[测试扩展](../../../../../../core_widgets/lib/src/cores/div/element/test_access.dart)，不写 RenderDiv。帧内检查仍更新 Widget。

2026-12-25 · 旧实现 `9b8efbd` · Windows x64，Ryzen 7 5800H，Flutter 3.50.3 / Dart 3.14.3。

[同树注入基准](injection_test.dart) · [Div 分项基准](div_get_var_test.dart) · [GC 采样](heap.dart) · [54 次独立运行的 212 条分组记录](index_results.jsonl)

**适用场景是很多常驻组件共享一批变量、每次只变其中少数键。** 原版已经按键过滤重建，这次减少的是查找命中者的工作和保存依赖的对象数，不是把以前 100 次必要的重建变成 1 次。5,000 人各读 10 键时，官方对照实验内，订阅堆增量从 5.62 降至 1.73 MiB；1,000 人中命中 10 人的测试帧从 0.910–2.011 降至 0.431–0.535 ms。整批卸载会变慢；所有人都要更新时，单个整表 InheritedWidget 更简单，通常也更快。

## 1. 一千条关系现在存在哪里？

100 个 Element 都读同样 10 键，逻辑关系仍是 1,000 条。旧版是 **100 个读者各有自己的键集合**，不是变量各维护 100 个 Element。新版在同一个多读者宿主中：

- [反向记录](../../../../../../core_widgets/lib/src/cores/div/style/internal/state/var_index.dart)用一个局部槽号代表一位读者。首批 30 个活跃键用一个整数掩码记录退订信息，额外键用单桶引用或集合，30 不是上限。只登记一个读者的宿主直接存人和首键，第二个键才建附加集合；第二个读者到来再建共享索引。生命周期登记单源直存，混读文本、选区等多个源时再升级。
- [正向桶](../../../../../../core_widgets/lib/src/cores/div/style/internal/state/var_bucket.dart)只存槽号。1 人直接存整数，2–8 人短数组；以后按覆盖跨度在非零块表与连续位图间转换。降到 4 人再回短数组，避免边界振荡。连续编号的 100 人 × 10 键，稠密位数据仅需 10 × 4 × 4 = 160 字节，**这不是总内存**。还要算 Flutter 的继承依赖、映射、槽表、对象头和反向记录。
- [提交](../../../../../../core_widgets/lib/src/cores/div/style/internal/state/vars_dependents.dart)以级联后的最终表为准。每个活跃键至多比较一次（延期读者的基线复查另计）。单键直接枚举；多键按块 OR 后收集快照；有一个变化键覆盖全员即可提前结束。全命中且都能当场通知、无延期时整批清旧桶，否则逐人判断。通知只清本源，下一次构建重新收集。外部构建停读仍允许旧键触发一次校准。
- 延期按 Element 保留首次已见值；回调新读键只补基线，回到旧值不重建。离树先退订再复用槽。槽表达到 128 个槽且实际读者缩至四分之一时重新编号，最后一人退场释放索引。销毁源同时释放最后一张变量表。
- 记活跃键数为 U，读者数为 R，关系数为 E。旧版未命中通常检查 E 条关系；新版未命中检查 U 个键。命中另付桶遍历、去重、命中者的退订与重建成本。多桶合并会临时分配按槽位计的位图。上游样式解析与变量表合并没有变，**不是端到端 O(变化键数)**。每个人都读不同键时 U 接近 R；超过掩码范围的离散关系仍可能使用集合。

## 2. 同一批 Element 订阅前后，GC 后多出多少内存？

按各实现自己的 `hot − control` 取差。先无订阅挂载并再做两次无订阅更新，之后同一批 Element 改读十键。每阶段由 VM Service 请求 GC，记录 Dart 堆用量；读者用弱引用核查身份及离树释放。数据包括框架登记和懒分配，不是精确 retained size、RSS、累计分配量或显存。小规模差分更易受 JIT 和框架噪声影响。

| 同树 5,000 人 × 10 键 | 订阅增量（字节） | MiB | 新版相较该项 |
|---|---:|---:|---:|
| 原版 Div | 5,896,192 | 5.62 | −69.2% |
| 新版 Div | 1,818,848 | 1.73 | — |
| InheritedWidget 整表 | 1,242,016 | 1.18 | +46.4% |
| InheritedModel 按键 | 4,735,456 | 4.52 | −61.6% |

独立的 `heapMatrix` 再核验一次，和上表是不同进程；最后一行是每个读者有自己的 Div，订阅一个缺失键。

| 分项 | 原版 KiB | 新版 KiB | 减少 |
|---|---:|---:|---:|
| 100 × 10 | 123.2 | 40.2 | 67.4% |
| 1,000 × 10 | 1,218.3 | 406.4 | 66.6% |
| 5,000 × 10 | 5,730.8 | 1,791.3 | 68.7% |
| 1,000 个独立宿主 × 1 | 957.3 | 411.5 | 57.0% |

100 人 × 10 键时，新增的 VM `_HashSetEntry` 从 1,100 个变为 100 个，新版有 100 个 `_VarReader`、10 个 `VarBucket`、1 个 `_VarIndex`。这些类计数仅辅助解释，不能把所有 HashSet 条目都归给变量。所有堆组保留宿主移走读者、再移走宿主，两次 GC 检查存活读者均为 0。历史采样的 `collectionBytes` 未跟踪新增的三个类，表内全用总堆差而非类名合计。

## 3. 与真实 Flutter 注入小部件同树对比

相同的 Directionality、稳定 Wrap 子树、StatelessWidget 读者、13 个预建 Symbol → int 键值和同一次首键切换。每人构建内取 10 个不同键，按命中与否选前十键或后移一键。Div 复用一次 `Div.of(context)`；InheritedWidget 只登记一次再查表；InheritedModel 每键调用 `inheritFrom(aspect:)`，由 `updateShouldNotifyDependent` 逐读者比较。官方整表和模型都用 mapEquals 判断整表变化。未给任何方案额外传变化键列表。

每次更新都核对读者构建数和读值总和。1,000 人未命中、1% 命中、全命中时，两个版本的 Div 和官方模型依次重建 **0 / 10 / 1,000** 人，整表为 **1,000 / 1,000 / 1,000** 人。不读变量组均为 0。文字组改用 120 个 72 × 24 的 ColoredBox + Text，实际命中 12 人，核验文字色块的颜色数量；整表构建 120 人，另三组各 12 人。

**完整测试帧 P50，单位 ms。** 正序和反序分别独立启动，报告两个 P50 的范围，不是置信区间。文字组只有一个负载，范围来自重复运行。

| 人数 | 负载 | 原版 Div | 新版 Div | InheritedWidget | InheritedModel |
|---:|---|---:|---:|---:|---:|
| 100 | 不读变量 | 0.375–0.829 | 0.368–0.698 | 0.361–0.391 | 0.321–0.355 |
| 100 | 改未读键 | 0.679–0.810 | 0.617–0.689 | 0.683–0.979 | 0.385–0.446 |
| 100 | 1% 命中 | 0.770–0.814 | 0.701–0.707 | 0.741–0.961 | 0.419–0.479 |
| 100 | 全部命中 | 1.548–1.813 | 1.041–1.448 | 0.618–1.223 | 0.899–1.097 |
| 1000 | 不读变量 | 0.446–0.819 | 0.405–0.472 | 0.295–0.395 | 0.300–0.371 |
| 1000 | 改未读键 | 0.764–2.821 | 0.356–0.410 | 1.929–2.789 | 0.801–1.002 |
| 1000 | 1% 命中 | 0.910–2.011 | 0.431–0.535 | 1.920–2.441 | 0.740–2.117 |
| 1000 | 全部命中 | 3.685–5.773 | 3.558–4.083 | 2.251–2.669 | 4.655–5.905 |
| 120 | 10% 文字色块 | 5.367–5.842 | 4.211–4.473 | 6.004–7.609 | 3.330–3.499 |

**1,000 人完整测试帧 P95，单位 ms。**

| 负载 | 原版 Div | 新版 Div | InheritedWidget | InheritedModel |
|---|---:|---:|---:|---:|
| 改未读键 | 0.860–4.902 | 0.436–0.456 | 4.428–7.041 | 1.070–1.238 |
| 1% 命中 | 1.250–3.291 | 0.521–0.665 | 2.345–4.296 | 0.785–2.963 |
| 全部命中 | 6.217–8.752 | 4.855–7.535 | 3.151–5.134 | 6.809–6.863 |

**怎么选：** 100 人小树和 120 人文字组中，官方模型比新版 Div 快；1,000 人共享键且只有少数命中时，索引的优势才明显。全员命中时整表免去每键登记，优势明显。如果业务已经需要 Div 的级联、覆盖和跨域语义，不必为减内存再包一层注入。只需要一个极小的整表广播源时，不建议为此引入 Div。

## 4. 分开看提交、重读与退出

第二个入口 `matrix` 先计帧外写入 RenderDiv.style 的同步时间（setter），随后独立计 pumpWidget（frame），两者不能相减。该入口的帧测量前已跑过整组 setter，预热不同，不能混入上节。1,000 人各读取 10 键，P50，单位 ms：

| 负载 | 原版 setter | 新版 setter | 原版 frame | 新版 frame |
|---|---:|---:|---:|---:|
| 改未读键 | 0.394–0.414 | 0.036–0.047 | 0.763–0.922 | 0.335–0.449 |
| 10 人命中 | 0.387–0.389 | 0.066–0.112 | 0.733–0.767 | 0.399–0.850 |
| 一键全员命中 | 0.729–0.783 | 0.239–0.477 | 3.425–3.625 | 2.836–3.121 |
| 十键全员命中 | 0.175–0.342 | 0.194–0.357 | 2.652–3.323 | 2.774–3.323 |

- 多键同时变化最多标脏一个读者一次，不是 10,000 次。但全员要重新读取，旧版在第一个不等键也可短路；十键全改未显示提速。稀疏组新版其中一次 frame P95 为 2.708 ms，高于旧版 0.821–0.846 ms，不能承诺尾延迟改善。
- 5,000 人各读同一热键，单轮全员命中 frame 从 9.917 降至 7.628 ms。每人读取互不相同的键时，改首键只重建 1 人，setter 从 0.603–0.732 降到 0.280–0.292 ms；改末键从 0.712–1.414 到 1.009–1.085 ms，结果重叠，不能说所有大表都加快。
- **代价：** 1,000 人各读 8 键时，预建 Widget 后整树挂载 P50 从 8.679–8.735 变为 9.719–10.686 ms，整树卸载从 1.265–1.529 变为 1.853–1.999 ms。无订阅挂载对照也有波动（6.565–6.930 → 6.479–7.743 ms）。反向退订和压缩有成本，频繁整树换页应优先复用 Element、限制常驻数量。
- **合入依据：** 在不改变公开 API、订阅命中集合和延期语义的前提下，减少常驻堆增量和共享键未命中/低命中的同步工作，并在同树文字负载比原版快。不是为了胜过所有注入方式。没有实机 Profile/AOT、Web 或 GPU 帧率结论。

## 5. 验证与复测

正确性用固定种子全扫描参考模型逐次核对 markNeedsBuild，避免只看已被 Flutter 合并的 build。覆盖位 31/32、63/64、高位稀疏块、溢出键、同键重读、缺失与数值类型、动态切换、压缩与复用、延期回滚、混合样式源、离树清理。见 [桶测试](../../../../../../core_widgets/test/src/cores/div/style/internal/state/var_bucket_test.dart)、[派发测试](../../../../../../core_widgets/test/src/cores/div/style/internal/state/vars_dispatch_test.dart)、[组件测试](../../../../../../core_widgets/test/src/cores/div/style/internal/cascade/vars_index_test.dart)。

在 `packages/benchmarks` 下执行 `flutter pub get` 后运行。复测旧版时，将 `packages/benchmarks` 的受版本控制文件复制到独立的 `9b8efbd` 源码副本同一路径，重新解析依赖，仅运行本目录的两个入口，不替换任何生产源码。无头 flutter_tester Debug/JIT，关闭语义，单并发。时间组不启用 VM Service，小树预热后每负载舍弃 7 次、保留 21 次，P95 是第二大值。挂载组交替顺序，预热 3 次后保留 11 次。每个堆组一个独立进程。进程调度、共享主机负载与 JIT 使毫秒以下样本有明显波动；不要把这些值当硬性 CI 阈值。

```powershell
# 同树：VAR_MODE = div / widget / model；VAR_REVERSE = 0 / 1
$env:VAR_N = '1000'; $env:VAR_CASE = 'inject'; $env:VAR_MODE = 'div'; $env:VAR_REVERSE = '0'
flutter test --no-pub --no-test-assets --concurrency=1 -r expanded test/src/cores/div/get_var/injection_test.dart
# 文字组：VAR_CASE = injectTiles, VAR_N = 120
$env:VAR_CASE = 'heapInject'; $env:VAR_N = '5000'
flutter test --no-pub --no-test-assets --concurrency=1 --enable-vmservice -r expanded test/src/cores/div/get_var/injection_test.dart

# Div 分项：VAR_CASE = matrix / shared / mount / catalog；VAR_MODE = default / reverse
$env:VAR_CASE = 'matrix'; $env:VAR_N = '100'; $env:VAR_MODE = 'default'
flutter test --no-pub --no-test-assets --concurrency=1 -r expanded test/src/cores/div/get_var/div_get_var_test.dart
# 堆：heapMatrix / heapRows
$env:VAR_CASE = 'heapMatrix'
flutter test --no-pub --no-test-assets --concurrency=1 --enable-vmservice -r expanded test/src/cores/div/get_var/div_get_var_test.dart
```

[分组记录](index_results.jsonl)中 impl 为 baseline / index / widget / model，group 对应 VAR_CASE，reverse 表示负载顺序，时间为微秒。记录保留每组的样本量、P50/P95 或分阶段堆数据，不是每一帧的原始跟踪。
