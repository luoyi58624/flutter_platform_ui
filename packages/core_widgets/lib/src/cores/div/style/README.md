# Div 的样式组合层

**只想计算样式？请先读 [StyleEngin 入口和三个独立用例](../../style/README.md)。** 这个目录只处理视图订阅、继承传播、动画和更新，声明求值在同级的 `cores/style`。

## Execution map

[Style](../../../styles/style/style.dart) is a sparse declaration. [RenderDiv](../render/div.dart) owns state bits, logical parent, animation drivers and two snapshots. `_targetResolved` holds the full cascade result. `_committedResolved` holds the sample used by [rendering](../render/README.md) and inherited by descendants. A field can change its target without changing pixels this frame.

| 阶段 | 代码 | 输入输出 |
| --- | --- | --- |
| 1. 收集 | [DivElement](../element/element.dart)、[Div](../div.dart)、[StyleVariants](../../../styles/style/variants.dart) | 声明、逻辑父级、受控位、环境和交互事实。`_flushInputs` 先完成一次提交，再通知读者。 |
| 2. 目标 | `_reresolve` → [StyleEngin.evaluate](../../style/engin.dart) → [ResolvedStyleBuilder](../../style/builder.dart) | 直接用已采集的状态，与独立入口共用同一份级联，不创建第二个状态持有者。只读父级的 committed，不读取父级的动画终点。 |
| 3. 当前帧 | `_syncKeyframes`、[CascadeTick.tick](cascade/tick.dart) | 先叠加关键帧，再对需要的属性过渡。无时间输入时直接使用目标。 |
| 4. 提交 | `_commitResolved` → [DamageRouter.route](damage.dart) | 在这里汇合手工 `applyStyle`、静态目标和动画。已有可信差异则复用，否则用 `CascadeTick.diff` 比较。 |
| 5. 时间推进 | `_onAnimTick` / `_onKeyframeTick` → `CascadeTick.writeFieldsFromAnimation` | 只按采样差异提交，不再解析 Style。 |
| 6. 使用值 | [RenderDiv.performLayout](../render/div.dart) | 用真实约束和内容算盒子。`'auto'` 不是引擎提前猜出的像素值。 |

## Cascade precedence

- [DivState](../../../styles/style/variants.dart) uses integer bits for conditions. [FieldMask](../../style/bit_mask.dart) uses two 30-bit segments indexed by `TransitionField` for properties. Keep the two index spaces separate. `StyleSpec.of` caches non-null declarations and `declaredMask` by object identity via `Expando`. Treat declarations and nested collections as immutable.
- `_scan` flattens the variant tree breadth first. A path matches when `(stateBits & conditions) == conditions`. Apply base first, then every matching branch. Later writes win per field. Deeper branches follow all shallower ones. Within a depth preserve parent order, then `StyleVariants._priority` order.
- **Sibling order, low to high.** `xs → sm → md → lg → xl → onHover → onTap → onFocusWithin → onFocus → onFocusVisible → onSelected → onDark → onDisabled`. A matching `onSelected.onDark` can override a top-level `onDisabled` for a shared field. Disabled suppresses hover and press. Environment subscriptions cover only referenced dark and [breakpoint](../../style/breakpoint.dart) states, including nested ones. Multiple breakpoint bits can match.
- **Special declarations.** `transition` and `animation` each take the last non-null list as a whole. `[]` clears that list. For a field, the last covering transition wins. `vars` merge by key. `onSelection` and `starting` have separate consumers. `validateConfiguration` rejects `options` and `textOptions` anywhere except the base, including nested states, breakpoints, selection, starting and keyframes.

## Resolved storage

[ResolvedStyle](../../../styles/style/resolved.dart) is immutable. `ResolvedStyleBuilder.fromParent` starts a new node. `fromExisting` patches an existing sample. Per-group buffers allocate on first write and preserve the base reference for equal results. `CascadeTick` skips identical field groups. A nonanimated initial commit can skip already-dirty work while retaining filter compositing bits and needed inheritance changes.

| Group | Starting value and exceptions |
| --- | --- |
| `box` | Local initial values. Includes dimensions, spacing, decoration, clipping, opacity, transforms and filters. |
| `inheritedBox` | Parent direction, cursor, pointer events, icon size and icon color. |
| `textStyle`, `textAlign` | Share the parent's Flutter `TextStyle` and inherit paragraph alignment independently. |
| Local text fields | Start `softWrap`, `textOverflow`, `maxLines`, `textDecorationLine` and `textBackgroundColor` at null. Local values never need to be stripped from the parent's style. |
| `local` | Local rendering options, text options, userSelect and selection colors participate in complete equality but not the inherited projection. |
| [inheritedVars](../../style/inherited_vars.dart) | Parent map merged with base and matching variants using `ElMergeModel.mergeValue` where applicable. Equal results reuse the previous instance. |

[Dimension.parse](../../../styles/style/dimension.dart) accepts numbers, numeric strings, percent strings and existing dimensions. Auto and invalid input yield null. Interpolation can produce a mixed pixel/percentage dimension internally. Literal `calc(...)` strings are unsupported. Percent and mixed dimensions require a finite reference at layout. The builder clears negative width, height or line height and nonpositive max lines.

## Motion and precedence

- **Transitions.** [StyleAnimationDriver](animation/driver.dart) tracks one [FieldAnimation](animation/field_animation.dart) per field. Equal current and target values cancel stale work. A running transition with the same destination keeps its timeline. A changed destination starts from the committed sample. Discrete fields apply immediately. A normal transition with both duration and delay zero commits synchronously. A nonzero delay still matters at zero duration.
- **Entry and auto lengths.** First attach resolves before enabling transitions. `_maybeStartEnterTransitions` pins eligible `starting` values for the first frame. Reattach skips entry. For auto width/height, the render host snapshots the starting box or measures the target during real layout. See [geometry and layout](../render/README.md#geometry-and-layout).
- **Theme.** A forced theme switch supplies duration and curve with zero delay. Fields in `inheritedThemeAnimationMask` already carry this frame's parent sample. Commit those directly and cancel their local transitions. Restarting them at every level would make deeper descendants lag.
- **Keyframes.** [KeyframeRunner](animation/keyframe_runner.dart) matches tracks by list slot. Equal keyframes preserve progress through timing changes. Changed keyframes rebuild the track. Missing endpoints come from the target. Later tracks win overlapping fields. Sample before the first commit, including restoration of removed tracks. Only fields contributed by this sample suppress local transitions. A delay without backwards fill leaves the base visible.
- **Clocks.** Transitions and keyframes have separate [AnimationClock](animation/frame_clock.dart) instances but share one ticker mode subscription. The first active clock subscribes; the last one releases it.

## Damage and inheritance

1. `fieldSpecs` binds declaration read, resolved read, builder write and interpolation to inheritance, discreteness, layout and paint flags. `DamageRouter` intersects the change mask with layout and paint masks independently. Transform, transform origin, clip path and clip behavior also invalidate semantics and overflow hit bounds. The render host handles compositing, cursor, clipper listeners and content-specific updates.
2. [DamageRouter](damage.dart) combines the parent snapshot, changed inherited fields, variables and theme samples into one [InheritedDelta](inheritance/inheritable_node.dart). [SubtreeWalker.walkWithState](inheritance/subtree_walker.dart) visits the nearest inherited descendants, including logical edges across trees.
3. `reresolveFromInheritance` stores the new parent **before** removing masked fields. A blocked field can stop there without losing the value to restore later. Fixed snapshots stop upstream changes completely.
4. A variable-only delta with no variant variables patches the variable group. A mixed delta uses at most one complete target calculation per direct child. Forward only what actually changed. No global mask or frame-level deduplication suppresses reentrant changes.

[InheritedVars](../../style/inherited_vars.dart) assumes immutable keys, values and declarations. A wide table with few overrides shares a normalized base and stores already merged values in a single read-only overlay. More overrides fall back to a flat map. Sibling comparisons reuse the base differences, but must still check both overlays. The render commit can reuse a previous equality decision only for the exact same input snapshot. This does not change which readers subscribe or when they can rebuild.

## Build dependencies and change points

[Div.of(context)](context.dart) subscribes on read. [StyleDependencyScope](dependency_scope.dart) resolves the host and removes subscriptions when readers leave or move.

| Read | Subscription |
| --- | --- |
| State getters | `DivStateSource` unions requested bits per reader within a frame. The first read in a later frame resets that reader's mask. Notify on intersecting bit changes. |
| `getVar<T>(key)` | [VarsBuildDependents](state/vars_dependents.dart) tracks missing and mistyped values too. A single reader uses direct storage; the [shared index](state/var_index.dart) unions changed [key buckets](state/var_bucket.dart) per commit. Deferred readers retain their original baseline. Clear keys only before a source-driven rebuild. |
| `textStyle` | `effectiveTextStyle` combines inherited text with the node's decoration line, background color and local `textOptions`. Paragraph alignment is separate. |
| `selectionStyle` | Walk logical ancestors for foreground and background independently. Subscribe to the hosts visited during lookup. |

[BuildDependencyPhase](state/build_dependency_phase.dart) records the update origin. During `persistentCallbacks` only physical Element descendants of that origin can be marked immediately. Defer other readers, including cross-overlay readers, to a post-frame flush.

**Adding a field.** Check the public declaration and generated helpers, enum index capacity (0–59), field spec, resolved group, builder and inheritance reset rules. Wire the actual consumer and verify damage flags. Use [BenchmarkProbe](../../../foundation/benchmark_probe.dart) for debug counters.

**Tests.** Start with [style_test.dart](../../../../../test/src/cores/div/style/style_test.dart) and [style tests](../../../../../test/src/cores/div/style/). Use `public_api`, `length` and `damage` for field contracts, `cascade/cascade` for priority and motion, `inheritance/subtree_walker` for traversal, `cascade/vars_dependency_collection` and `cascade/reader_cleanup` for subscriptions, `animation/keyframe_fill` and `animation/ticker_mode` for clocks. Test filenames end in `_test.dart`.
