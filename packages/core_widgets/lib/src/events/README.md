# Events

Import [`package:core_widgets/event.dart`](../../event.dart) for public event declarations and propagation control. Render hosts such as Div are imported separately from `cores.dart`.

## Architecture

One `EventDispatcher` per participating render host. One `_Route` per active pointer, shared by all participating Div hosts in hit-test order, with at most one Flutter arena entry. A host can belong to several routes. Pointer dispatch follows actual hits. Keyboard and focus dispatch walk the current render ancestors.

| Source | Responsibility |
| --- | --- |
| [event.dart](event.dart) | Public `Event`, `EventConfig` and handler types. [details.dart](details.dart) defines `EventDetails` and its typed subclasses. Generated copy/merge lives in `event.g.dart`. |
| [../cores/div/render/div.dart](../cores/div/render/div.dart) | `RenderDiv` owns hit testing, lazy dispatcher creation, content-local coordinates, tap bounds, hover and pressed styles. |
| [shape.dart](shape.dart) | `EventShape` encodes callback presence in five masks. `Event.operator ==` compares shape, config, cursor and behavior. Replacing a closure can preserve equality. |
| [dispatcher.dart](dispatcher.dart) | Host registration, raw delivery, event replacement, resource cleanup. The next six files are parts of this library. |
| [pointer_route.dart](pointer_route.dart) | `_Route` joins hits, registers with `pointerRouter`, coordinates the arena, orders gesture phases and samples velocity. |
| [ownership.dart](ownership.dart) | `_PointerOwnership`, pending raw delivery, `eagerGesture`, ancestor drag queries and scale upgrades. |
| [tap.dart](tap.dart) | Route-local tap candidates and long-press deadlines. Host-local press feedback and multi-tap history. |
| [drag.dart](drag.dart) | Route-local candidates, axis lock and fling recovery. One active `_Drag` per host. |
| [scale.dart](scale.dart) | Each route tracks members. Each host combines pointer positions in `_ScaleState.points`. |
| [keyboard.dart](keyboard.dart) | Key repeat, activation-key pairing and focus bubbling. FocusNode integration lives in [../cores/div/focus/binding.dart](../cores/div/focus/binding.dart). |

## Pointer execution order

1. `RenderDiv.hitTest` checks the global drag barrier, opacity, transform, clipping, child eligibility and self hit. `opaque` claims blank space, `deferToChild` requires a child hit, `translucent` can add the host while returning false on blank space. Disabled surfaces normally block children and hits behind them. Inherited `pointerEvents.none` allows a Div descendant to re-enable hits.
2. `handleEvent` keys `_raw` by `input.original ?? input`. Down or PanZoomStart joins `_routes[pointer]` before raw delivery. Matching tap or transform capabilities register the shared arena entry. Raw-only and style-only hosts do not register by themselves.
3. `_Route.handle → _begin` runs through Flutter's pointer router. Order is DragDown negotiation → TapDown and press feedback → multi-tap counting and long-press scheduling → scale registration. PanZoom skips taps. Pure pressed styles can receive feedback without tap candidates.
4. `_move` processes hosts inner to outer. Flush queued raw input, verify receipt via `_lastInput` identity, update tap eligibility, resume deferred starts, update active drags, advance scale/rotation, then try new drags. Inner gestures can delay outer raw moves until ownership is known. Never replay a raw event by walking parents.
5. `_end` drops hosts blocked from raw Up, stops timers, estimates velocity, hands off or finishes drags, rechecks tap bounds, tries fling recovery, dispatches TapUp, resolves or queues final taps, then removes scale points. `close` unregisters the route. Arena acceptance can still deliver `pendingUp` after close.
6. Physical Cancel/Removed abandons pending ownership, tries drag handoff, cancels gestures and closes. Arena rejection cancels derived gestures while eligible hosts can still receive raw input. Hover and pointer signals bypass the Down route. A prevented or fully consumed nonzero scroll signal registers a response with `pointerSignalResolver`.

## Propagation and ownership

`stopPropagation()` affects the current dispatch and its dependent phases. It cannot undo callbacks already delivered.

| Stop site | Effect on later Div hosts |
| --- | --- |
| PointerDown / PanZoomStart | Exclude them from the entire pointer sequence. |
| PointerMove / PanZoomUpdate | Skip this input and its derived updates. Future moves can resume. Never add skipped displacement back at release. |
| PointerUp | Drop hosts that missed Up and cancel their participating interactions. |
| TapDown / other button Down | Block that button's remaining tap phases, including long press and outer feedback for the primary button. Preserve raw and drag participation. [StopPropagation](stop_propagation.dart) uses primary TapDown. |
| TapUp / Tap | Stopped Up cancels remaining eligible outer taps. Stopped Tap only cuts the current final traversal. |
| DoubleTapDown / TripleTapDown | Suppress the matching outer multi-tap completion for this round. |
| DragDown / DragStart | Block outer drag candidates for this pointer, including re-registration. Stopped Start also cancels already driven outer drags. |
| DragUpdate / ScaleUpdate / RotationUpdate | Stop only that update. Scale and rotation use independent flags. |
| ScaleStart | Remove outer scale participation on the involved routes and clean up affected outer gestures. |
| DragEnd / ScaleEnd | Started outer gestures denied normal completion receive Cancel. |

- **Cancel is per participant.** Raw cancellation delivers a Flutter `PointerCancelEvent`. Gesture cancellation passes the triggering `PointerEvent`, with `null` for keyboard tap cancellation. Each participant completes cleanup independently. Physical cancellation clears drag → scale → tap after raw cancellation. Per-host `drop` handles raw cancellation when required, then tap → drag → scale.
- **Default actions.** `preventDefault()` sets a flag for consumers such as buttons, long press, key handling and signal resolution. It neither stops propagation nor consumes displacement. Call `preserveFocus()` during raw PointerDown, before the render host requests focus.
- **Arena vs ownership.** `_Route.claim()` requests a Flutter arena win for the route. `eagerGesture()` additionally selects one Div owner. Pending requests queue competing raw input. Failure rechecks queued input. Success retires other hosts, including descendants, before notifying losers. Owner removal does not revive them. Validate the original Down identity against pointer reuse.
- **Options.** `cancelSelfTap: true` cancels the owner's existing tap eligibility while preserving paired TapUp and drag. `allowScaleUpgrade: true` retains eligible scale participants only. Validate every involved route before committing a multi-pointer takeover.

## Gesture invariants

- Config resolves per field from instance → `Event.defaultConfig` → built-in fallback. Explicit false, zero and empty device sets count. `dragDevices` gates drag and scale.
- **Tap.** `pressed` tracks paired release, `eligible` tracks potential activation, `outside` tracks temporary exit. Default primary exit sends TapCancel and re-entry can send TapDown again. Explicit `tapCancelDistance` makes cancellation permanent. Other buttons default to 10 logical pixels. TapUp alone never proves activation.
- **Timing.** Touch feedback timers start at Down (defaults 0/100 ms). Multi-tap history is per host (300 ms). Only the local `onTap` waits unless `ignoreDoubleTapDelay` is true. A deferred Tap never re-bubbles. Long press uses one timer per route (500 ms default), earliest deadline first, ties inner to outer. Prevention preserves tap eligibility. Otherwise claim and cancel taps. Stopping an accepted long press also invokes `exclusive`.
- **Drag.** `onDragDown` alone cannot start a drag. Free and axis-specific groups are mutually exclusive. Compare cumulative displacement, horizontal wins ties. Free drag and horizontal intent with both axes use pan slop, other axes use hit slop unless overridden. Ordinary Start sets a zero-offset baseline. Passive drag can coexist with Tap. Fling recovery on Up can synthesize Start/Update/End and cancels taps.
- **Nested scrolling.** `_registerDrag` and `_waitingFor` defer an outer drag to its own router position so it cannot jump ahead of an intervening Flutter Scrollable via an inner tap. Consume only actual movement with `consumeDelta` or `consumePrimaryDelta`. Outer updates receive the remaining displacement. `hasAncestorDragConsumer` checks compatible Div participants on this route.
- **Scale.** Two valid touches reserve arena participation before recognition. Starting a multi-touch pinch suppresses outer drags but allows outer scaling unless Start is stopped. Active touch-count changes rebase focal point, mean radius and first-pair angle while preserving scale/rotation. Normal End occurs on the last lift, despite the older `onScaleEnd` comment. PanZoom uses `position + pan` and per-event `panDelta`.
- **Keyboard.** Only the primary focus's `keyboardActivation` policy starts a paired TapDown/Up/Cancel sequence. The default is `none`; `enter` activates on the first Enter or numpad Enter down, `space` on a matching Space up, and `button` supports both. Raw key events bubble before the default click follows the press path. Calling `preventDefault()` on key down or on Space up cancels the click. Repeats only invoke explicit `onKeyRepeat` listeners, throttled per physical key (100 ms by default).

## Lifecycle and regression tests

- The `EventDispatcher.event` setter updates closures even when shape is unchanged. Structural changes can cancel incompatible gestures and `reseed` live candidates. Respect blocked sets, `_revision` and object identity after synchronous callbacks. Never retarget an already delivered event to a replacement handler.
- `RenderDiv.detach` preserves input for reparenting. Disable terminates active subtree branches, including hosts in `_retaining` with delayed taps, press timers or held keys. Dispose releases registrations. Ordinary eager drag never acquires [DragPointerLock](drag_pointer_lock.dart). Web secondary-click suppression lives in [browser_context_menu_web.dart](browser_context_menu_web.dart) with a [native stub](browser_context_menu.dart).
- [Tests](../../../test/src/events/) use `*_test.dart`. Start with `propagation_contract`, `callback_order_contract`, `ownership`, `drag_gesture_contract`, `scale_two_finger`, `keyboard_tap` or `dispatch_reentrancy`. Use `div` and `scale_scroll` for real hit paths and Flutter scroll competition.
