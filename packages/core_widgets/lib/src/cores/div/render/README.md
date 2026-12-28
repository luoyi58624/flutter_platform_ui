# Div rendering

## Entry points

**只画一份现成的结果**：从 [RenderDiv.resolved](div.dart) 进入，`applyStyle` → `_commitResolved` → 布局和绘制。传入的是当前帧，不需要 Style、Event、Element、父级查找或时钟。[独立挂载示例](../../../../../test/src/cores/div/render/resolved_test.dart)

**追踪普通 Div**：从 [Div.createRenderObject](../div.dart) 进入，依次看 [绑定](binding.dart) → [计算与采样](timeline.dart) → [提交](div.dart)。`_targetResolved` 是目标，`committedResolvedStyle` 才是本帧显示和传给子级的值。下列 part 共用同一节点的字段，不增设宿主对象。

| Source | Responsibility |
| --- | --- |
| [element_host.dart](element_host.dart) | `RenderElementHost` exposes widget, ticker mode and pointer focus operations. Direct render-object use can lack a host. |
| [div.dart](div.dart) | 两种构造器、当前帧提交、布局、绘制、命中、语义与生命周期。保留原声明构造器和手工子类。 |
| [binding.dart](binding.dart) | `RenderDivStateAccess` 只给包内组件用。首挂绑定、批量更新、跨树父级、状态与变量读者、释放。 |
| [input.dart](input.dart) | 根据声明和读者按需创建 EventEngin，处理坐标、悬停和按压反馈。 |
| [timeline.dart](timeline.dart) | `_reresolve` 只在输入变化时向 [StyleEngin](../style/engin/engin.dart) 要目标，`_commitSample` 只提交动画采样。过渡的 auto 端点由真实布局提供。 |
| [test_access.dart](test_access.dart) | 仅内部测试可见的只读资源与目标检查，不从公共入口导出。 |
| [../style/internal/content.dart](../style/internal/content.dart) | `DivContent` routes text and font glyphs to the [text engine](../text/README.md) and explicit vector icon payloads to [IconEngine](../icon/engine.dart). Switching modules releases the old element binding before replacing its render content. |
| [box_insets.dart](box_insets.dart), [layout_reference.dart](layout_reference.dart) | `_BoxLayout` solves the box model. `_LayoutReferenceBox` tracks per-axis percentage references and their consumers. |
| [_intrinsics.dart](_intrinsics.dart), [content_sizes.dart](content_sizes.dart) | Intrinsic dimension queries and paired min/max content measurements. |
| [paint_controller.dart](paint_controller.dart), [box_painter.dart](box_painter.dart) | `_PaintController` selects operations and owns reusable resources. `DivBoxPainter` resolves geometry, transforms and decoration drawing. |
| [hit_bounds.dart](hit_bounds.dart), [scroll_cursor_freeze.dart](scroll_cursor_freeze.dart) | Overflow bounds, proxy hit tests and cursor stability during scrolling. |
| [observer.dart](observer.dart) | `DivRenderObserver` exposes committed appearance, semantics, style changes and selected interaction state to other render objects. |

## Configuration and lifetime

1. **Content.** With `_content == null`, `_singleWidgetChild` is `firstChild`. Otherwise `updateContent` uses `DivContent.create` and delegates measurement, positioning, paint, hit tests, transforms, cursor and semantics. Container mixins support inline render children. Treating them as independently laid-out siblings breaks text flow. The element can update a listenable payload through `tryUpdatePayload` and falls back to a rebuild when the binding cannot reuse it.
2. **Attach.** `_bindStyleParent` prefers a live logical ancestor and registers a separate edge only when it differs from the physical one. Preinstalled children wait for the parent's committed snapshot (`_attachStyle`); ordinary Elements mount top down. The first commit already accepts reentrant ancestor changes. Mounting itself suppresses transitions, and only the first attach can run `_maybeStartEnterTransitions`. If a logical parent disappears, the edge falls back to the nearest physical ancestor.
3. **Update.** `updateWidgetConfiguration` validates declarations before mutating the inputs. Disabled cancels active input through the old event handlers. `_flushInputs` resolves the latest combined configuration, then publishes state. A reader can need notification without a style calculation.
4. **Commit.** `_reresolve` runs the [style cascade](../style/README.md) and stores the target. `_commitResolved` installs the current snapshot, synchronizes opacity and cursor updates, notifies inherited, text and variable readers, calls `DivContent.styleCommit` and updates clipper listening. Filter changes refresh compositing bits. `DamageRouter.route` handles field-based invalidation. A variables-only commit can have an empty field mask.
5. **Detach.** Unlink cross-tree ancestry, suspend the engine with `detach()`, detach content, cancel transitions, clear pending auto measurements, reset keyframes and unlisten from the clipper. Reattach resolves again without replaying entry transitions. `dispose` releases retained resources and registrations.

**Fixed snapshots.** [RenderDiv.resolved](../style/engin/README.md) starts directly at commit and accepts `applyStyle` for subsequent frames. It never registers an upstream style parent, automatic input, or a clock. Both modes use the same layout and painting.

## Geometry and layout

| Quantity | Local meaning |
| --- | --- |
| `size` | Parent-constrained outer footprint including margin. |
| `boxOrigin`, `boxSize` | Visual box at `margin.topLeft`. Size includes padding and excludes margin. Border and outline consume no layout space. |
| `contentOrigin` | `boxOrigin + effectivePadding.topLeft`. Event coordinates use this origin. Alignment can move the widget child further. |
| Child offset | Final position in `BoxParentData` or content-managed inline offsets. Use these for painting, baseline queries and coordinate conversion. |

`_layoutSimpleLeaf` handles two cases without deriving child constraints or searching for ancestor sizes: empty boxes with pixel or absent dimensions, and self-painted content such as text with neither dimension specified. The latter lays out under the incoming constraints and aligns to the final constrained size. Both publish percentage references and clear stale origins. Render children, margins, padding, limits, factors, aspect ratios, pending auto measurements, subclasses and dry queries use the general path below.

1. `performLayout` dirties hit bounds and synchronizes delegated padding. `delegatePadding` transfers padding consumption to a descendant. The host omits it from layout and intrinsics while the consumer reads `resolvedPadding`. Changes invalidate the consumer's layout. `releasePadding` checks consumer identity.
2. `_prepareLayout → _BoxLayout.resolve` deflates margin, resolves dimensions, min/max and aspect ratio, then subtracts padding for child constraints. The axis maximum caps a conflicting minimum. An explicit extent can limit the child while leaving it free to shrink. Alignment loosens widget constraints.
3. Percent and mixed pixel/percentage lengths use a bounded axis maximum. On an unbounded axis, look up the nearest finite ancestor reference for that axis. An explicit or tight extent minus padding can supply one. An unavailable reference leaves the length unresolved. Publish references before real child layout. When one changes, invalidate dependent consumers up to intervening providers. Dry layout and dry baseline queries must leave published references intact.
4. `_layoutContent` measures the child or engine. `resolveSize` prefers explicit dimensions, then valid factors times natural size including padding. A used factor suppresses final aspect-ratio inference. Clamp the box, compute its inner area, reposition the aligned widget child, constrain the outer footprint, then call `finishLayout` for specialized content. Intrinsic queries can bypass child measurement when explicit sizes or ratio already decide the answer.
5. **Auto transitions.** Only width and height take snapshots. An auto start uses the current `_boxSize`. An auto destination defers measurement to `_resolvePendingAutoLengthSnapshots` in real layout. Measure pending axes together with `_targetResolved`, updated children and current constraints. Restore committed references and lay out the visible sample. The target probe must never become the final child geometry.

## Paint and compositing

- `paint` caches the empty and solid-rectangle cases by `ResolvedBox` identity in `_directPaintFor`. Radius alone needs no decoration pass. Allocate a controller on demand. `classifyPaintOps` selects the bit set. A plain solid background uses one rectangle before content. On changes, retire stale image painters, filter handles and dash caches.
- **Wrappers, outside in.** `filter` → effective transform → local opacity if required → `clipPath` → `_emitBoxOps`. A custom path clips the entire decorated box. Acquire the current canvas inside each painting callback.
- **Box order.** Backdrop filter → outset shadows → background color → image → gradient → inset shadows → content → border → outline. The backdrop's composited clip applies only to the filter, reusing the enclosing clip for a custom path. Non-opaque backgrounds require clipping outset shadows out of the box interior. `clipBehavior` wraps only content. Rounded decoration alone does not clip descendants.
- **Opacity.** Plain, unadorned text without a selection participant folds alpha into the foreground color when opacity is the only paint operation. This avoids clipping glyph edges to the engine’s estimated layer bounds. Other hosts with alpha 1–254 and no filters use a retained `OpacityLayer`. Changing between these paths invalidates compositing bits. With filters present the controller applies opacity locally. Each path applies alpha exactly once.

## Hit testing and semantics

1. `hitTest` handles the [drag barrier](../event/drag_pointer_lock.dart), rejects nonpositive opacity, then calls `addWithPaintTransform`. Keep the effective matrix consistent with paint and `applyPaintTransform`. Inside the box, test the custom path first or the enabled rounded clip. Outside, only overflow can reach descendants.
2. `OverflowHitBounds.hitBoundsPre` caches the local union of self and eligible transformed child bounds, limited by clips. `hitTestBounds` includes the host transform for its parent. Dirty the cache on layout and transform/clip damage. If no participating ancestor exists, skip subsequent upward walks until detach. `OverflowHitProxyRegistry` bridges intervening render boxes only for participating `OverflowHitTestHost` ancestors and checks geometry, clips and paint order.
3. Disabled hosts skip children. Inherited `pointerEvents.none` probes for a re-enabled Div descendant before admitting its path. Test children before self. Translucent blank space can add an entry while returning false. The input bridge hands the entire hit path to the [event system](../event/README.md). Hover-only styling can work without a dispatcher.
4. [RenderDivSemanticsFrame](../semantics/frame.dart) uses visual box geometry, excludes margin and offsets the child relative to that box. When debugging accessibility, check focus, semantic container boundaries and blocking of sibling semantics separately from pointer hit behavior.

## Regression tests

[Render tests](../../../../../test/src/cores/div/render/) use `*_test.dart`. Start with `layout`, `layout_reference` and `intrinsics_cache` for measurement, `opacity` and `outline` for decoration, `pixel_snap`, `transform_direction` and `render` for coordinate and host behavior. Cross-check animated dimensions in [style_test.dart](../../../../../test/src/cores/div/style/style_test.dart) and real pointer paths in [event tests](../../../../../test/src/cores/div/event/).
