# Div style resolution

## Execution map

[Style](../../../styles/style/style.dart) is a sparse declaration. [RenderDiv](../render/div.dart) owns state bits, logical parent, animation drivers and two snapshots. `_targetResolved` holds the full cascade result. `_committedResolved` holds the sample used by [rendering](../render/README.md) and inherited by descendants. A field can change its target without changing pixels this frame.

| Step | Code | Output |
| --- | --- | --- |
| 1. Collect | [DivElement](../element/element.dart), [EnvironmentStates.read](environment/responsive.dart), `updateWidgetConfiguration` | Style parent, declaration, controlled and environment bits. Input and focus can change interaction bits independently. |
| 2. Index | [StyleSpec](cascade/spec.dart), [fieldSpecs](internal/field_spec.dart) | Sparse field values, declaration mask, ordered variants and flags for possible animation or variable overrides. |
| 3. Resolve | `_reresolve → _syncKeyframeRunner` → [CascadeTick.tick](cascade/tick.dart) → [StyleResolver.resolve](cascade/resolver.dart) | Align keyframe tracks before diffing. Resolve from the parent's committed snapshot and the current state. |
| 4. Diff | [ResolvedStyleBuilder](resolved/builder.dart), `CascadeTick.tick` | `newTarget`, `newCommitted` and `changedMask`. Hold animated fields at the current sample while immediate fields take effect. |
| 5. Commit | `_commitResolved` → [DamageRouter.route](damage.dart) | Publish the visible snapshot, notify readers, invalidate pipeline stages and propagate inherited fields. Sample pinned keyframes synchronously after cascade. |
| 6. Tick | `_onAnimTick` or `_applyKeyframeSample` → `CascadeTick.writeFieldsFromAnimation` | Compare samples against committed values, batch actual differences into one builder and re-enter commit. Skip equal samples. |

## Cascade precedence

- [DivState](state/state.dart) uses integer bits for conditions. [FieldMask](internal/bit_mask.dart) uses two 30-bit segments indexed by `TransitionField` for properties. Keep the two index spaces separate. `StyleSpec.of` caches non-null declarations and `declaredMask` by object identity via `Expando`. Treat declarations and nested collections as immutable.
- `_scan` flattens the variant tree breadth first. A path matches when `(stateBits & conditions) == conditions`. Apply base first, then every matching branch. Later writes win per field. Deeper branches follow all shallower ones. Within a depth preserve parent order, then `selfVariantEntries` order.
- **Sibling order, low to high.** `xs → sm → md → lg → xl → onHover → onTap → onFocusWithin → onFocus → onFocusVisible → onSelected → onDark → onDisabled`. A matching `onHover.onTap` can override a top-level `onDisabled` for a shared field. The disabled input gate still applies. Environment subscriptions cover only referenced dark and [breakpoint](environment/breakpoint.dart) states, including nested ones. Multiple breakpoint bits can match.
- **Special declarations.** `transition` and `animation` each take the last non-null list as a whole. `[]` clears that list. For a field, the last covering transition wins. `vars` merge by key. `onSelection` and `starting` have separate consumers. `validateConfiguration` rejects `options` and `textOptions` anywhere except the base, including nested states, breakpoints, selection, starting and keyframes.

## Resolved storage

[ResolvedStyle](../../../styles/style/resolved.dart) is immutable. `ResolvedStyleBuilder.fromParent` starts a new node. `fromExisting` patches an existing sample. Per-group buffers allocate on first write and preserve the base reference for equal results. `CascadeTick` skips identical field groups. A nonanimated initial commit can skip already-dirty work while retaining filter compositing bits and needed inheritance changes.

| Group | Starting value and exceptions |
| --- | --- |
| `box` | Local initial values. Includes dimensions, spacing, decoration, clipping, opacity, transforms and filters. |
| `inheritedBox` | Parent direction, cursor, pointer events, icon size and icon color. |
| `textStyle`, `textAlign` | Share the parent's Flutter `TextStyle` and inherit paragraph alignment independently. |
| Local text fields | Start `softWrap`, `textOverflow`, `maxLines`, `textDecorationLine` and `textBackgroundColor` at null. Local values never need to be stripped from the parent's style. |
| [inheritedVars](resolved/inherited_vars.dart) | Parent map merged with base and matching variants using `ElMergeModel.mergeValue` where applicable. Equal results reuse the previous instance. |

[Dimension.parse](../../../styles/style/dimension.dart) accepts numbers, numeric strings, percent strings and existing dimensions. Auto and invalid input yield null. Interpolation can produce a mixed pixel/percentage dimension internally. Literal `calc(...)` strings are unsupported. Percent and mixed dimensions require a finite reference at layout. The builder clears negative width, height or line height and nonpositive max lines.

## Motion and precedence

- **Transitions.** [StyleAnimationDriver](animation/driver.dart) tracks one [FieldAnimation](animation/field_animation.dart) per field. Equal current and target values cancel stale work. A running transition with the same destination keeps its timeline. A changed destination starts from the committed sample. Discrete fields apply immediately. A normal transition with both duration and delay zero commits synchronously. A nonzero delay still matters at zero duration.
- **Entry and auto lengths.** First attach resolves before enabling transitions. `_maybeStartEnterTransitions` pins eligible `starting` values for the first frame. Reattach skips entry. For auto width/height, the render host snapshots the starting box or measures the target during real layout. See [geometry and layout](../render/README.md#geometry-and-layout).
- **Theme.** A forced theme switch supplies duration and curve with zero delay. Fields in `inheritedThemeAnimationMask` already carry this frame's parent sample. Commit those directly and cancel their local transitions. Restarting them at every level would make deeper descendants lag.
- **Keyframes.** [KeyframeRunner](animation/keyframe_runner.dart) matches tracks by list slot. Equal keyframes preserve progress through timing changes. Changed keyframes rebuild the track. Missing endpoints come from the target. Later tracks win overlapping fields. `activeFieldsMask` includes fields needing restoration after a track stops contributing. Cascade holds pinned fields and suppresses normal transitions. Sampling writes the current overrides or restores the underlying target. If a transition is still active for a field, `_applyKeyframeSample` excludes it.
- **Clocks.** Transitions and keyframes have separate [AnimationClock](animation/frame_clock.dart) lifetimes tied to ticker mode. Keyframes run through their own path. Detach cancels transitions and resets the keyframe runner.

## Damage and inheritance

1. `fieldSpecs` binds declaration read, resolved read, builder write and interpolation to inheritance, discreteness, layout and paint flags. `DamageRouter` intersects the change mask with layout and paint masks independently. Transform, transform origin, clip path and clip behavior also invalidate semantics and overflow hit bounds. The render host handles compositing, cursor, clipper listeners and content-specific updates.
2. Intersect with `inheritedFieldsMask` and enter [InheritancePropagator](inheritance/propagator.dart). [SubtreeWalker.walkWithState](inheritance/subtree_walker.dart) follows nearest [InheritableNode](inheritance/inheritable_node.dart) children through intervening render objects. The host includes logically attached children across trees and excludes children owned by another style parent.
3. Subtract each child's explicit **base** inherited declarations. Prune an empty branch. Otherwise call `reresolveFromInheritance` with the parent's committed snapshot. Forward the child's committed values to the next level. `_activeWalkMask` suppresses reentrant propagation of fields already being walked. Restore the previous mask on exit so siblings stay independent.
4. An active variant can intercept an inherited theme field. Retain the latest parent snapshot, stop the intercepted sample before grandchildren and recompute when the variant lifts.
5. **Variables bypass field masks.** A changed map triggers `reresolveVarsFromInheritance` even with an empty `changedMask`. Patch both target and committed variable groups when possible. Variant variable declarations require a full cascade. Equality stops redundant propagation.

[InheritedVars](resolved/inherited_vars.dart) assumes immutable keys, values and declarations. A wide table with few overrides shares a normalized base and stores already merged values in a single read-only overlay. More overrides fall back to a flat map. Sibling comparisons reuse the base differences, but must still check both overlays. The render commit can reuse a previous equality decision only for the exact same input snapshot. This does not change which readers subscribe or when they can rebuild.

## Build dependencies and change points

[Div.of(context)](context.dart) subscribes on read. [StyleDependencyScope](dependency_scope.dart) resolves the host and removes subscriptions when readers leave or move.

| Read | Subscription |
| --- | --- |
| State getters | `DivStateSource` unions requested bits per reader within a frame. The first read in a later frame resets that reader's mask. Notify on intersecting bit changes. |
| `getVar<T>(key)` | [VarsBuildDependents](state/vars_dependents.dart) tracks missing and mistyped values too. A single reader uses direct storage; the [shared index](state/var_index.dart) unions changed [key buckets](state/var_bucket.dart) per commit. Deferred readers retain their original baseline. Clear keys only before a source-driven rebuild. |
| `textStyle` | `effectiveTextStyle` combines inherited text with the node's decoration line, background color and local `textOptions`. Paragraph alignment is separate. |
| `selectionStyle` | Walk logical ancestors for foreground and background independently. Subscribe to the hosts visited during lookup. |

[BuildDependencyPhase](state/build_dependency_phase.dart) records the update origin. During `persistentCallbacks` only physical Element descendants of that origin can be marked immediately. Defer other readers, including cross-overlay readers, to a post-frame flush.

**Adding a field.** Check the public declaration and generated helpers, enum index capacity (0–59), field spec, resolved group, builder and inheritance reset rules. Wire the actual consumer and verify damage flags. Use [BenchmarkProbe](internal/benchmark_probe.dart) for debug counters.

**Tests.** Start with [style_test.dart](../../../../../test/src/cores/div/style/style_test.dart) and [style tests](../../../../../test/src/cores/div/style/). Use `public_api`, `length` and `damage` for field contracts, `cascade/cascade` for priority and motion, `inheritance/subtree_walker` for traversal, `cascade/vars_dependency_collection` and `cascade/reader_cleanup` for subscriptions, `animation/keyframe_fill` and `animation/ticker_mode` for clocks. Test filenames end in `_test.dart`.
