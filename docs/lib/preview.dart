import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widget_previews.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'examples/base_widgets/badge.dart';
import 'examples/base_widgets/button.dart';
import 'examples/base_widgets/button_expand.dart';
import 'examples/base_widgets/button_group.dart';
import 'examples/base_widgets/button_multi.dart';
import 'examples/base_widgets/button_states.dart';
import 'examples/base_widgets/canvas.dart';
import 'examples/base_widgets/card.dart';
import 'examples/base_widgets/choices.dart';
import 'examples/base_widgets/dialog.dart';
import 'examples/base_widgets/drawer.dart';
import 'examples/base_widgets/dropdown.dart';
import 'examples/base_widgets/folders.dart';
import 'examples/base_widgets/form.dart';
import 'examples/base_widgets/groups.dart';
import 'examples/base_widgets/input.dart';
import 'examples/base_widgets/levels.dart';
import 'examples/base_widgets/list.dart';
import 'examples/base_widgets/menu.dart';
import 'examples/base_widgets/multi_select.dart';
import 'examples/base_widgets/navigation.dart';
import 'examples/base_widgets/number.dart';
import 'examples/base_widgets/picker.dart';
import 'examples/base_widgets/preview.dart';
import 'examples/base_widgets/range.dart';
import 'examples/base_widgets/schedule.dart';
import 'examples/base_widgets/select.dart';
import 'examples/base_widgets/skeleton.dart';
import 'examples/base_widgets/slider.dart';
import 'examples/base_widgets/switch.dart';
import 'examples/base_widgets/switch_drag.dart';
import 'examples/base_widgets/switch_track.dart';
import 'examples/base_widgets/table.dart';
import 'examples/base_widgets/table_basic.dart';
import 'examples/base_widgets/table_notes.dart';
import 'examples/base_widgets/table_stock.dart';
import 'examples/base_widgets/tabs.dart';
import 'examples/base_widgets/tags.dart';
import 'examples/base_widgets/textarea.dart';
import 'examples/base_widgets/tooltip.dart';
import 'examples/base_widgets/tree.dart';
import 'examples/base_widgets/validation.dart';
import 'examples/base_widgets/watermark.dart';
import 'examples/cores/anchor.dart';
import 'examples/cores/bars.dart';
import 'examples/cores/box.dart';
import 'examples/cores/changes.dart';
import 'examples/cores/checkpoint.dart';
import 'examples/cores/directions.dart';
import 'examples/cores/document.dart';
import 'examples/cores/draft.dart';
import 'examples/cores/fields.dart';
import 'examples/cores/find.dart';
import 'examples/cores/inline.dart';
import 'examples/cores/manual.dart';
import 'examples/cores/pointer.dart';
import 'examples/cores/presence.dart';
import 'examples/cores/selection.dart';
import 'examples/cores/start.dart';
import 'examples/div/basic.dart';
import 'examples/div/breakpoint.dart';
import 'examples/div/button.dart';
import 'examples/div/choice.dart';
import 'examples/div/content.dart';
import 'examples/div/disabled.dart';
import 'examples/div/element.dart';
import 'examples/div/engines.dart';
import 'examples/div/live.dart';
import 'examples/div/overflow.dart';
import 'examples/div/paint.dart';
import 'examples/div/particles.dart';
import 'examples/div/performance.dart';
import 'examples/div/position.dart';
import 'examples/div/progress.dart';
import 'examples/div/spacing.dart';
import 'examples/div/theme.dart';
import 'examples/div/transform.dart';
import 'examples/event/drag.dart';
import 'examples/event/hover.dart';
import 'examples/event/keyboard.dart';
import 'examples/event/propagation.dart';
import 'examples/event/relay.dart';
import 'examples/event/scale.dart';
import 'examples/event/tap.dart';
import 'examples/event/wheel.dart';
import 'examples/host.dart';
import 'examples/ios_ui/button.dart';
import 'examples/ios_ui/start.dart';
import 'examples/material2_ui/buttons.dart';
import 'examples/material2_ui/cards.dart';
import 'examples/material2_ui/checks.dart';
import 'examples/material2_ui/choices.dart';
import 'examples/material2_ui/dialog.dart';
import 'examples/material2_ui/feedback.dart';
import 'examples/material2_ui/fields.dart';
import 'examples/material2_ui/filters.dart';
import 'examples/material2_ui/form.dart';
import 'examples/material2_ui/menu_list.dart';
import 'examples/material2_ui/menus.dart';
import 'examples/material2_ui/navigation.dart';
import 'examples/material2_ui/overlays.dart';
import 'examples/material2_ui/picker.dart';
import 'examples/material2_ui/progress.dart';
import 'examples/material2_ui/quantity.dart';
import 'examples/material2_ui/range.dart';
import 'examples/material2_ui/ripple.dart';
import 'examples/material2_ui/save.dart';
import 'examples/material2_ui/schedule.dart';
import 'examples/material2_ui/segments.dart';
import 'examples/material2_ui/select.dart';
import 'examples/material2_ui/settings.dart';
import 'examples/material2_ui/start.dart';
import 'examples/material2_ui/tab_state.dart';
import 'examples/material2_ui/table.dart';
import 'examples/material2_ui/tabs.dart';
import 'examples/material2_ui/theme.dart';
import 'examples/material2_ui/toolbar.dart';
import 'examples/material2_ui/tree.dart';
import 'examples/material2_ui/variants.dart';
import 'examples/scroll/axes.dart';
import 'examples/scroll/basic.dart';
import 'examples/scroll/editor.dart';
import 'examples/scroll/list.dart';
import 'examples/scroll/mixed.dart';
import 'examples/scroll/nested.dart';
import 'examples/scroll/pages.dart';
import 'examples/scroll/performance.dart';
import 'examples/scroll/physics.dart';
import 'examples/scroll/position.dart';
import 'examples/scroll/recycle.dart';
import 'examples/scroll/refresh.dart';
import 'examples/scroll/single.dart';
import 'examples/scroll/table.dart';
import 'examples/scroll/tiles.dart';
import 'examples/scroll/viewport.dart';
import 'examples/win_ui/actions.dart';
import 'examples/win_ui/appearance.dart';
import 'examples/win_ui/appointment.dart';
import 'examples/win_ui/buttons.dart';
import 'examples/win_ui/color.dart';
import 'examples/win_ui/commands.dart';
import 'examples/win_ui/details.dart';
import 'examples/win_ui/dialogs.dart';
import 'examples/win_ui/documents.dart';
import 'examples/win_ui/fields.dart';
import 'examples/win_ui/fields_more.dart';
import 'examples/win_ui/files.dart';
import 'examples/win_ui/flyout.dart';
import 'examples/win_ui/keys.dart';
import 'examples/win_ui/lists.dart';
import 'examples/win_ui/magnifier.dart';
import 'examples/win_ui/menus.dart';
import 'examples/win_ui/modes.dart';
import 'examples/win_ui/navigation.dart';
import 'examples/win_ui/options.dart';
import 'examples/win_ui/pager.dart';
import 'examples/win_ui/progress.dart';
import 'examples/win_ui/range.dart';
import 'examples/win_ui/rating.dart';
import 'examples/win_ui/rebar.dart';
import 'examples/win_ui/rich.dart';
import 'examples/win_ui/search.dart';
import 'examples/win_ui/simple_combo.dart';
import 'examples/win_ui/sliders.dart';
import 'examples/win_ui/sort.dart';
import 'examples/win_ui/spectrum.dart';
import 'examples/win_ui/start.dart';
import 'examples/win_ui/task.dart';
import 'examples/win_ui/tiles.dart';
import 'examples/win_ui/window.dart';
import 'examples/win_ui/workspace.dart';
import 'examples/win_ui/zoom.dart';

/// Shapes and motion.
@Preview(name: 'Shapes and motion', group: 'Div', size: .new(640, 144))
Widget divBasic() => Center(
  child: FittedBox(fit: .scaleDown, child: rectangles),
);

/// Button surfaces.
@Preview(name: 'Button surfaces', group: 'Div', size: .new(640, 136))
Widget divButton() => const ButtonExample();

/// Alignment.
@Preview(name: 'Alignment', group: 'Div', size: .new(640, 224))
Widget divPosition() => const PositionExample();

/// Padding and margin.
@Preview(name: 'Padding and margin', group: 'Div', size: .new(640, 224))
Widget divSpacing() => const SpacingExample();

/// Text overflow.
@Preview(name: 'Text overflow', group: 'Div', size: .new(640, 260))
Widget divOverflow() => const OverflowExample();

/// Rich content.
@Preview(name: 'Rich content', group: 'Div', size: .new(640, 240))
Widget divContent() => const ContentExample();

/// Check in.
@Preview(name: 'Check in', group: 'Div', size: .new(640, 128))
Widget divLive() => const LiveTextExample();

/// Follow.
@Preview(name: 'Follow', group: 'Div', size: .new(640, 128))
Widget divChoice() => const ChoiceExample();

/// Disable an action.
@Preview(name: 'Disable an action', group: 'Div', size: .new(640, 184))
Widget divDisabled() => const DisabledExample();

/// Borders, gradients and shadows.
@Preview(
  name: 'Borders, gradients and shadows',
  group: 'Div',
  size: .new(640, 216),
)
Widget divPaint() => const PaintExample();

/// Day and night.
@Preview(name: 'Day and night', group: 'Div', size: .new(640, 194))
Widget divTheme() => const ThemeExample();

/// Container breakpoints.
@Preview(name: 'Container breakpoints', group: 'Div', size: .new(640, 168))
Widget divBreakpoint() => const BreakpointExample();

/// Progress transition.
@Preview(name: 'Progress transition', group: 'Div', size: .new(640, 132))
Widget divProgress() => const ProgressExample();

/// Transform origin.
@Preview(name: 'Transform origin', group: 'Div', size: .new(640, 226))
Widget divTransform() => const TransformExample();

/// Read a live node.
@Preview(name: 'Read a live node', group: 'Div', size: .new(640, 120))
Widget divElement() => const ElementExample();

/// Standalone rendering.
@Preview(name: 'Standalone rendering', group: 'Div', size: .new(640, 156))
Widget divEngines() => const Div(
  event: .new(behavior: .deferToChild),
  child: EnginesExample(),
);

/// Mount 100 rows.
@Preview(name: 'Mount 100 rows', group: 'Div', size: .new(640, 256))
Widget divPerformance() => const PerformanceExample();

/// Compare per-particle renderers with shared motion.
@Preview(name: 'Particle rendering', group: 'Div', size: .new(640, 500))
Widget divParticles() => const ParticlesExample();

/// Enter and leave.
@Preview(name: 'Enter and leave', group: 'Div', size: .new(640, 254))
Widget divPresence() => const CoreExample(child: PresenceExample());

/// Tap coordinates.
@Preview(name: 'Tap coordinates', group: 'EventEngin', size: .new(640, 148))
Widget eventHost() => const Div(
  event: .new(behavior: .deferToChild),
  child: HostExample(),
);

/// Tap, double tap and hold.
@Preview(
  name: 'Tap, double tap and hold',
  group: 'EventEngin',
  size: .new(640, 160),
)
Widget eventTap() => const TapExample();

/// Pointer tracking.
@Preview(name: 'Pointer tracking', group: 'EventEngin', size: .new(640, 166))
Widget eventHover() => const HoverExample();

/// Event bubbling.
@Preview(name: 'Event bubbling', group: 'EventEngin', size: .new(640, 236))
Widget eventPropagation() => const PropagationExample();

/// Keyboard activation.
@Preview(name: 'Keyboard activation', group: 'EventEngin', size: .new(640, 124))
Widget eventKeyboard() => const KeyboardExample();

/// Drag a sticker.
@Preview(name: 'Drag a sticker', group: 'EventEngin', size: .new(640, 196))
Widget eventDrag() => const DragExample();

/// Share a drag.
@Preview(name: 'Share a drag', group: 'EventEngin', size: .new(640, 232))
Widget eventRelay() => const RelayExample();

/// Wheel input.
@Preview(name: 'Wheel input', group: 'EventEngin', size: .new(640, 164))
Widget eventWheel() => const WheelExample();

/// Pinch and rotate.
@Preview(name: 'Pinch and rotate', group: 'EventEngin', size: .new(640, 296))
Widget eventScale() => const ScaleExample();

/// Vertical and horizontal.
@Preview(name: 'Vertical and horizontal', group: 'Scroll', size: .new(640, 288))
Widget scrollBasic() => const ScrollBasic();

/// Short and long content.
@Preview(name: 'Short and long content', group: 'Scroll', size: .new(640, 296))
Widget scrollSingle() => const ScrollSingle();

/// Zoom a custom viewport around the first visible cell.
@Preview(name: 'Zoomable board', group: 'Scroll', size: .new(640, 592))
Widget scrollBoard() => const Center(child: ScrollBoard());

/// Stretch and bounce.
@Preview(name: 'Stretch and bounce', group: 'Scroll', size: .new(640, 284))
Widget scrollPhysics() => const ScrollPhysicsExample();

/// Jump and animate.
@Preview(name: 'Jump and animate', group: 'Scroll', size: .new(640, 286))
Widget scrollPosition() => const ScrollPositionExample();

/// Jump to row 90000.
@Preview(name: 'Jump to row 90000', group: 'Scroll', size: .new(640, 348))
Widget scrollList() => const ScrollList();

/// Mixed heights.
@Preview(name: 'Mixed heights', group: 'Scroll', size: .new(640, 304))
Widget scrollMixed() => const ScrollMixed();

/// Grid and masonry.
@Preview(name: 'Grid and masonry', group: 'Scroll', size: .new(640, 348))
Widget scrollTiles() => const ScrollTiles();

/// Recycle by type.
@Preview(name: 'Recycle by type', group: 'Scroll', size: .new(640, 294))
Widget scrollRecycle() => const ScrollRecycle();

/// Two axes.
@Preview(name: 'Two axes', group: 'Scroll', size: .new(640, 352))
Widget scrollAxes() => const ScrollAxes();

/// Wrap long lines and jump to a logical line.
@Preview(name: 'Wrap and jump to a line', group: 'Scroll', size: .new(640, 392))
Widget scrollEditor() => const ScrollEditor();

/// Pinned rows and columns.
@Preview(name: 'Pinned rows and columns', group: 'Scroll', size: .new(640, 338))
Widget scrollTable() => const ScrollTable();

/// Pull to refresh.
@Preview(name: 'Pull to refresh', group: 'Scroll', size: .new(640, 308))
Widget scrollRefresh() => const ScrollRefresh();

/// Paging.
@Preview(name: 'Paging', group: 'Scroll', size: .new(640, 282))
Widget scrollPages() => const ScrollPages();

/// Nested scrolling.
@Preview(name: 'Nested scrolling', group: 'Scroll', size: .new(640, 306))
Widget scrollNested() => const ScrollNested();

/// Compare ListView and VirtualList with the same fixed-height rows.
@Preview(
  name: 'List benchmark: 100,000 rows',
  group: 'Scroll',
  size: .new(640, 480),
)
Widget scrollListPerformance() => const ScrollPerformance.list();

/// Compare GridView and VirtualGrid with the same two-column layout.
@Preview(
  name: 'Grid benchmark: 100,000 items',
  group: 'Scroll',
  size: .new(640, 480),
)
Widget scrollGridPerformance() => const ScrollPerformance.grid();

/// Scrollbar modes.
@Preview(name: 'Scrollbar modes', group: 'Scroll', size: .new(640, 314))
Widget scrollBars() => const CoreExample(child: ScrollBarsExample());

/// Insert and remove without a jump.
@Preview(
  name: 'Insert and remove without a jump',
  group: 'Scroll',
  size: .new(640, 360),
)
Widget scrollChanges() => const CoreExample(child: ScrollChangesExample());

/// First Div.
@Preview(name: 'First Div', group: 'Core', size: .new(640, 160))
Widget coreStart() => const CoreExample();

/// Anchor and dismiss.
@Preview(name: 'Anchor and dismiss', group: 'Popup', size: .new(640, 276))
Widget popupAnchor() => const CoreExample(child: AnchorExample());

/// Pointer coordinates.
@Preview(name: 'Pointer coordinates', group: 'Popup', size: .new(640, 286))
Widget popupPointer() => const CoreExample(child: PointerExample());

/// Manual controls.
@Preview(name: 'Manual controls', group: 'Popup', size: .new(640, 306))
Widget popupManual() => const CoreExample(child: ManualPopupExample());

/// Compare placement and alignment.
@Preview(
  name: 'Compare placement and alignment',
  group: 'Popup',
  size: .new(640, 400),
)
Widget popupDirections() => const CoreExample(child: DirectionsExample());

/// Select across blocks.
@Preview(name: 'Select across blocks', group: 'Selection', size: .new(640, 278))
Widget selectionText() => const CoreExample(child: SelectTextExample());

/// Select and copy.
@Preview(name: 'Select and copy', group: 'Selection', size: .new(640, 328))
Widget selectionDocument() => const CoreExample(child: DocumentExample());

/// Marquee selection.
@Preview(name: 'Marquee selection', group: 'Selection', size: .new(640, 250))
Widget selectionBox() => const CoreExample(child: BoxExample());

/// Single-line fields.
@Preview(name: 'Single-line fields', group: 'Editable', size: .new(640, 290))
Widget editFields() => const CoreExample(child: EditFieldsExample());

/// Draft history.
@Preview(name: 'Draft history', group: 'Editable', size: .new(640, 332))
Widget editDraft() => const CoreExample(child: DraftExample());

/// Watch the selection and restore a saved note.
@Preview(
  name: 'Save and restore a note',
  group: 'Editable',
  size: .new(640, 258),
)
Widget editCheckpoint() => const CoreExample(child: CheckpointExample());

/// Find and replace one match at a time.
@Preview(name: 'Find and replace', group: 'Editable', size: .new(640, 272))
Widget editFind() => const CoreExample(child: FindExample());

/// Inline tags.
@Preview(name: 'Inline tags', group: 'Editable', size: .new(640, 226))
Widget editInline() => const CoreExample(child: InlineExample());

/// A button without a skin.
@Preview(
  name: 'A button without a skin',
  group: 'Base widgets',
  size: .new(640, 136),
)
Widget baseButton() => const CoreExample(child: BaseButtonExample());

/// Primary, outline and disabled actions.
@Preview(
  name: 'Primary, outline and disabled actions',
  group: 'Base widgets',
  size: .new(640, 240),
)
Widget baseButtonStates() =>
    const CoreExample(child: BaseButtonStatesExample());

/// Disclosure with a custom child.
@Preview(
  name: 'Disclosure with a custom child',
  group: 'Base widgets',
  size: .new(640, 232),
)
Widget baseButtonExpand() =>
    const CoreExample(child: BaseButtonExpandExample());

/// A text-only switch.
@Preview(
  name: 'A text-only switch',
  group: 'Base widgets',
  size: .new(640, 132),
)
Widget baseSwitch() => const CoreExample(child: BaseSwitchExample());

/// Paint the track and label together.
@Preview(
  name: 'Paint the track and label together',
  group: 'Base widgets',
  size: .new(640, 210),
)
Widget baseSwitchTrack() => const CoreExample(child: BaseSwitchTrackExample());

/// Drag to preview and wait for confirmation.
@Preview(
  name: 'Drag to preview and wait for confirmation',
  group: 'Base widgets',
  size: .new(640, 184),
)
Widget baseSwitchDrag() => const CoreExample(child: BaseSwitchDragExample());

/// Commands and single selection.
@Preview(
  name: 'Commands and single selection',
  group: 'Base widgets',
  size: .new(640, 212),
)
Widget baseButtonGroup() => const CoreExample(child: BaseButtonGroupExample());

/// Limit multiple selections and style each item.
@Preview(
  name: 'Limit multiple selections and style each item',
  group: 'Base widgets',
  size: .new(640, 242),
)
Widget baseButtonMulti() => const CoreExample(child: BaseButtonMultiExample());

/// Radio, checkbox and toggle tag.
@Preview(
  name: 'Radio, checkbox and toggle tag',
  group: 'Base widgets',
  size: .new(640, 198),
)
Widget baseChoices() => const CoreExample(child: BaseChoicesExample());

/// Single choice and limited checkboxes.
@Preview(
  name: 'Single choice and limited checkboxes',
  group: 'Base widgets',
  size: .new(640, 238),
)
Widget baseGroups() => const CoreExample(child: BaseGroupsExample());

/// Removable tags and a mixed checkbox.
@Preview(
  name: 'Removable tags and a mixed checkbox',
  group: 'Base widgets',
  size: .new(640, 224),
)
Widget baseTags() => const CoreExample(child: BaseTagsExample());

/// Bind a plain input and echo its value.
@Preview(
  name: 'Bind a plain input and echo its value',
  group: 'Base widgets',
  size: .new(640, 168),
)
Widget baseInput() => const CoreExample(child: BaseInputExample());

/// Compose a short note and clear it.
@Preview(
  name: 'Compose a short note and clear it',
  group: 'Base widgets',
  size: .new(640, 260),
)
Widget baseTextarea() => const CoreExample(child: BaseTextareaExample());

/// Number stepper with a unit and bounds.
@Preview(
  name: 'Number stepper with a unit and bounds',
  group: 'Base widgets',
  size: .new(640, 160),
)
Widget baseNumber() => const CoreExample(child: BaseNumberExample());

/// Bind a field by name.
@Preview(
  name: 'Bind a field by name',
  group: 'Base widgets',
  size: .new(640, 206),
)
Widget baseForm() => const CoreExample(child: BaseFormExample());

/// Validate, submit and reset a booking.
@Preview(
  name: 'Validate, submit and reset a booking',
  group: 'Base widgets',
  size: .new(640, 344),
)
Widget baseValidation() => const CoreExample(child: BaseValidationExample());

/// Read a slider without a skin.
@Preview(
  name: 'Read a slider without a skin',
  group: 'Base widgets',
  size: .new(640, 182),
)
Widget baseSlider() => const CoreExample(child: BaseSliderExample());

/// Range with steps, ticks and custom thumbs.
@Preview(
  name: 'Range with steps, ticks and custom thumbs',
  group: 'Base widgets',
  size: .new(640, 196),
)
Widget baseRange() => const CoreExample(child: BaseRangeExample());

/// Vertical sliders with independent levels.
@Preview(
  name: 'Vertical sliders with independent levels',
  group: 'Base widgets',
  size: .new(640, 286),
)
Widget baseLevels() => const CoreExample(child: BaseLevelsExample());

/// Plain single choice.
@Preview(
  name: 'Plain single choice',
  group: 'Base widgets',
  size: .new(640, 262),
)
Widget baseSelect() => const CoreExample(child: BaseSelectExample());

/// Search and select up to two places.
@Preview(
  name: 'Search and select up to two places',
  group: 'Base widgets',
  size: .new(640, 368),
)
Widget baseMultiSelect() => const CoreExample(child: BaseMultiSelectExample());

/// Link two columns and skip unavailable choices.
@Preview(
  name: 'Link two columns and skip unavailable choices',
  group: 'Base widgets',
  size: .new(640, 290),
)
Widget basePicker() => const CoreExample(child: BasePickerExample());

/// Limit dates and round time slots.
@Preview(
  name: 'Limit dates and round time slots',
  group: 'Base widgets',
  size: .new(640, 510),
)
Widget baseSchedule() => const CoreExample(child: BaseScheduleExample());

/// Plain card and list items.
@Preview(
  name: 'Plain card and list items',
  group: 'Base widgets',
  size: .new(640, 199),
)
Widget baseList() => const CoreExample(child: BaseListExample());

/// Group settings with dividers and selected rows.
@Preview(
  name: 'Group settings with dividers and selected rows',
  group: 'Base widgets',
  size: .new(640, 336),
)
Widget baseCard() => const CoreExample(child: BaseCardExample());

/// Numeric, text and dot badges.
@Preview(
  name: 'Numeric, text and dot badges',
  group: 'Base widgets',
  size: .new(640, 198),
)
Widget baseBadge() => const CoreExample(child: BaseBadgeExample());

/// Keep loaded content under a skeleton.
@Preview(
  name: 'Keep loaded content under a skeleton',
  group: 'Base widgets',
  size: .new(640, 262),
)
Widget baseSkeleton() => const CoreExample(child: BaseSkeletonExample());

/// A watermark over interactive content.
@Preview(
  name: 'A watermark over interactive content',
  group: 'Base widgets',
  size: .new(640, 252),
)
Widget baseWatermark() => const CoreExample(child: BaseWatermarkExample());

/// Bare tabs with a disabled item.
@Preview(
  name: 'Bare tabs with a disabled item',
  group: 'Base widgets',
  size: .new(640, 224),
)
Widget baseTabs() => const CoreExample(child: BaseTabsExample());

/// Scaffold with a top bar and bottom navigation.
@Preview(
  name: 'Scaffold with a top bar and bottom navigation',
  group: 'Base widgets',
  size: .new(640, 312),
)
Widget baseNavigation() => const CoreExample(child: BaseNavigationExample());

/// Expand branches with plain tree rows.
@Preview(
  name: 'Expand branches with plain tree rows',
  group: 'Base widgets',
  size: .new(640, 236),
)
Widget baseTree() => const CoreExample(child: BaseTreeExample());

/// Styled tree with expand and collapse controls.
@Preview(
  name: 'Styled tree with expand and collapse controls',
  group: 'Base widgets',
  size: .new(640, 312),
)
Widget baseFolders() => const CoreExample(child: BaseFoldersExample());

/// A table with nested fields and formatted distances.
@Preview(
  name: 'Read nested fields',
  group: 'Base widgets',
  size: .new(640, 184),
)
Widget baseTableBasic() => const CoreExample(child: BasicTableExample());

/// Sort and select rows with custom cells.
@Preview(
  name: 'Sort and select rows with custom cells',
  group: 'Base widgets',
  size: .new(640, 296),
)
Widget baseTable() => const CoreExample(child: BaseTableExample());

/// Filter stock, keep selected rows and recalculate the total.
@Preview(
  name: 'Filter and total stock',
  group: 'Base widgets',
  size: .new(640, 360),
)
Widget baseTableStock() => const CoreExample(child: StockTableExample());

/// Save an edited note to the right order after sorting.
@Preview(
  name: 'Edit an expanded row',
  group: 'Base widgets',
  size: .new(640, 312),
)
Widget baseTableNotes() => const CoreExample(child: OrderTableExample());

/// Hover hints and click menus.
@Preview(
  name: 'Hover hints and click menus',
  group: 'Base widgets',
  size: .new(640, 268),
)
Widget baseTooltip() => const CoreExample(child: BaseTooltipExample());

/// Dropdown panel with a speech bubble.
@Preview(
  name: 'Dropdown panel with a speech bubble',
  group: 'Base widgets',
  size: .new(640, 286),
)
Widget baseDropdown() => const CoreExample(child: BaseDropdownExample());

/// Share a command list with a context menu.
@Preview(
  name: 'Share a command list with a context menu',
  group: 'Base widgets',
  size: .new(640, 346),
)
Widget baseMenu() => const CoreExample(child: BaseMenuExample());

/// Return a value from a plain dialog.
@Preview(
  name: 'Return a value from a plain dialog',
  group: 'Base widgets',
  size: .new(640, 244),
)
Widget baseDialog() => const CoreExample(child: BaseDialogExample());

/// Choose from a bottom drawer and confirm.
@Preview(
  name: 'Choose from a bottom drawer and confirm',
  group: 'Base widgets',
  size: .new(640, 350),
)
Widget baseDrawer() => const CoreExample(child: BaseDrawerExample());

/// Swipe between plain pages.
@Preview(
  name: 'Swipe between plain pages',
  group: 'Base widgets',
  size: .new(640, 218),
)
Widget basePreview() => const CoreExample(child: BasePreviewExample());

/// Zoom, rotate and reset a paged canvas.
@Preview(
  name: 'Zoom, rotate and reset a paged canvas',
  group: 'Base widgets',
  size: .new(640, 332),
)
Widget baseCanvas() => const CoreExample(child: BaseCanvasExample());

/// First Material button.
@Preview(
  name: 'First Material button',
  group: 'Material 2',
  size: .new(640, 184),
)
Widget m2Start() => const M2StartExample();

/// Add to cart.
@Preview(name: 'Add to cart', group: 'Material 2', size: .new(640, 274))
Widget m2Buttons() => const M2StartExample(child: M2ButtonsExample());

/// Notification settings.
@Preview(
  name: 'Notification settings',
  group: 'Material 2',
  size: .new(640, 324),
)
Widget m2Settings() => const M2StartExample(child: M2SettingsExample());

/// Validate a form.
@Preview(name: 'Validate a form', group: 'Material 2', size: .new(640, 406))
Widget m2Form() => const M2StartExample(child: M2FormExample());

/// Choice controls.
@Preview(name: 'Choice controls', group: 'Material 2', size: .new(640, 410))
Widget m2Choices() => const M2StartExample(child: M2ChoicesExample());

/// Search and select.
@Preview(name: 'Search and select', group: 'Material 2', size: .new(640, 398))
Widget m2Select() => const M2StartExample(child: M2SelectExample());

/// Linked columns.
@Preview(name: 'Linked columns', group: 'Material 2', size: .new(640, 376))
Widget m2Picker() => const M2StartExample(child: M2PickerExample());

/// Schedule a visit.
@Preview(name: 'Schedule a visit', group: 'Material 2', size: .new(640, 570))
Widget m2Schedule() => const M2StartExample(child: M2ScheduleExample());

/// Progress and slider.
@Preview(name: 'Progress and slider', group: 'Material 2', size: .new(640, 256))
Widget m2Progress() => const M2StartExample(child: M2ProgressExample());

/// Sort and select.
@Preview(name: 'Sort and select', group: 'Material 2', size: .new(640, 338))
Widget m2Table() => const M2StartExample(child: M2TableExample());

/// Project tree.
@Preview(name: 'Project tree', group: 'Material 2', size: .new(640, 322))
Widget m2Tree() => const M2StartExample(child: M2TreeExample());

/// Page navigation.
@Preview(name: 'Page navigation', group: 'Material 2', size: .new(640, 318))
Widget m2Navigation() => const M2StartExample(child: M2NavigationExample());

/// Draft and preview.
@Preview(name: 'Draft and preview', group: 'Material 2', size: .new(640, 306))
Widget m2Tabs() => const M2StartExample(
  child: Div(
    style: .new(alignment: .topCenter),
    child: M2TabsExample(),
  ),
);

/// File actions.
@Preview(name: 'File actions', group: 'Material 2', size: .new(640, 384))
Widget m2Menus() => const M2StartExample(child: M2MenusExample());

/// Floating toolbar.
@Preview(name: 'Floating toolbar', group: 'Material 2', size: .new(640, 298))
Widget m2Toolbar() => const M2StartExample(child: M2ToolbarExample());

/// Messages and undo.
@Preview(name: 'Messages and undo', group: 'Material 2', size: .new(640, 314))
Widget m2Feedback() => const M2StartExample(child: M2FeedbackExample());

/// Drawer and confirmation.
@Preview(
  name: 'Drawer and confirmation',
  group: 'Material 2',
  size: .new(640, 418),
)
Widget m2Overlays() => const M2StartExample(child: M2OverlaysExample());

/// Button variants and semantic colors.
@Preview(
  name: 'Button variants and semantic colors',
  group: 'Material 2',
  size: .new(640, 400),
)
Widget m2Variants() => const M2StartExample(child: M2VariantsExample());

/// Loading, disabled and full-width buttons.
@Preview(
  name: 'Loading, disabled and full-width buttons',
  group: 'Material 2',
  size: .new(640, 236),
)
Widget m2Save() => const M2StartExample(child: M2SaveExample());

/// Button hit area and ripple bounds.
@Preview(name: 'Tap the grey edges', group: 'Material 2', size: .new(640, 200))
Widget m2Ripple() => const M2StartExample(child: M2RippleExample());

/// Style a live text sample with a multi-select group.
@Preview(
  name: 'Style a live text sample with a multi-select group',
  group: 'Material 2',
  size: .new(640, 232),
)
Widget m2Filters() => const M2StartExample(child: M2FiltersExample());

/// Outlined, raised and selectable cards.
@Preview(
  name: 'Outlined, raised and selectable cards',
  group: 'Material 2',
  size: .new(640, 306),
)
Widget m2Cards() => const M2StartExample(child: M2CardsExample());

/// Prefixes, password visibility and text limits.
@Preview(
  name: 'Prefixes, password visibility and text limits',
  group: 'Material 2',
  size: .new(640, 380),
)
Widget m2Fields() => const M2StartExample(child: M2FieldsExample());

/// Numeric precision and live totals.
@Preview(
  name: 'Numeric precision and live totals',
  group: 'Material 2',
  size: .new(640, 220),
)
Widget m2Quantity() => const M2StartExample(child: M2QuantityExample());

/// Select all with a mixed state.
@Preview(
  name: 'Select all with a mixed state',
  group: 'Material 2',
  size: .new(640, 282),
)
Widget m2Checks() => const M2StartExample(child: M2ChecksExample());

/// Range selection and buffered playback.
@Preview(
  name: 'Range selection and buffered playback',
  group: 'Material 2',
  size: .new(640, 262),
)
Widget m2Range() => const M2StartExample(child: M2RangeExample());

/// Independent picker columns with a disabled option.
@Preview(
  name: 'Independent picker columns with a disabled option',
  group: 'Material 2',
  size: .new(640, 310),
)
Widget m2Segments() => const M2StartExample(child: M2SegmentsExample());

/// Custom dialog footer and return values.
@Preview(
  name: 'Custom dialog footer and return values',
  group: 'Material 2',
  size: .new(640, 352),
)
Widget m2Dialog() => const M2StartExample(child: M2DialogExample());

/// Grouped menu with nested commands.
@Preview(
  name: 'Grouped menu with nested commands',
  group: 'Material 2',
  size: .new(640, 326),
)
Widget m2MenuList() => const M2StartExample(child: M2MenuListExample());

/// Preserve or recreate the inactive tab.
@Preview(
  name: 'Preserve or recreate the inactive tab',
  group: 'Material 2',
  size: .new(640, 362),
)
Widget m2TabState() => const M2StartExample(child: M2TabStateExample());

/// Local primary color.
@Preview(name: 'Local primary color', group: 'Material 2', size: .new(640, 320))
Widget m2Theme() => const M2StartExample(child: M2ThemeExample());

/// First Windows button.
@Preview(name: 'First Windows button', group: 'Windows', size: .new(640, 184))
Widget winStart() => const WinStartExample();

/// Flat and Aero.
@Preview(name: 'Flat and Aero', group: 'Windows', size: .new(640, 258))
Widget winAppearance() => const WinAppearanceExample();

/// Buttons and repeat.
@Preview(name: 'Buttons and repeat', group: 'Windows', size: .new(640, 294))
Widget winButtons() => const WinStartExample(child: WinButtonsExample());

/// Backup options.
@Preview(name: 'Backup options', group: 'Windows', size: .new(640, 338))
Widget winOptions() => const WinStartExample(child: WinOptionsExample());

/// Export settings.
@Preview(name: 'Export settings', group: 'Windows', size: .new(640, 332))
Widget winFields() => const WinStartExample(child: WinFieldsExample());

/// Search and command line.
@Preview(
  name: 'Search and command line',
  group: 'Windows',
  size: .new(640, 358),
)
Widget winSearch() => const WinStartExample(child: WinSearchExample());

/// Calendar and time.
@Preview(name: 'Calendar and time', group: 'Windows', size: .new(640, 554))
Widget winAppointment() =>
    const WinStartExample(child: WinAppointmentExample());

/// Palette and custom colors.
@Preview(
  name: 'Palette and custom colors',
  group: 'Windows',
  size: .new(640, 514),
)
Widget winColor() => const WinStartExample(child: WinColorExample());

/// File menus.
@Preview(name: 'File menus', group: 'Windows', size: .new(640, 366))
Widget winMenus() => const WinStartExample(child: WinMenusExample());

/// Rename and properties.
@Preview(name: 'Rename and properties', group: 'Windows', size: .new(640, 472))
Widget winDialogs() => const WinStartExample(child: WinDialogsExample());

/// Navigation and profile.
@Preview(name: 'Navigation and profile', group: 'Windows', size: .new(640, 332))
Widget winNavigation() => const WinStartExample(child: WinNavigationExample());

/// Document tabs.
@Preview(name: 'Document tabs', group: 'Windows', size: .new(640, 372))
Widget winDocuments() => const WinStartExample(child: WinDocumentsExample());

/// File browser.
@Preview(name: 'File browser', group: 'Windows', size: .new(640, 350))
Widget winFiles() => const WinStartExample(child: WinFilesExample());

/// Details and sorting.
@Preview(name: 'Details and sorting', group: 'Windows', size: .new(640, 264))
Widget winDetails() => const WinStartExample(child: WinDetailsExample());

/// Usage history.
@Preview(name: 'Usage history', group: 'Windows', size: .new(640, 354))
Widget winProgress() => const WinStartExample(child: WinProgressExample());

/// Notes on the taskbar.
@Preview(name: 'Notes on the taskbar', group: 'Windows', size: .new(640, 436))
Widget winWindow() => const WinStartExample(child: WinWindowExample());

/// Tiles and quick actions.
@Preview(
  name: 'Tiles and quick actions',
  group: 'Windows',
  size: .new(640, 378),
)
Widget winTiles() => const WinStartExample(child: WinTilesExample());

/// Toggle, split and drop-down buttons.
@Preview(
  name: 'Toggle, split and drop-down buttons',
  group: 'Windows',
  size: .new(640, 310),
)
Widget winActions() => const WinStartExample(child: WinActionsExample());

/// Half-star ratings and feedback states.
@Preview(
  name: 'Half-star ratings and feedback states',
  group: 'Windows',
  size: .new(640, 262),
)
Widget winRating() => const WinStartExample(child: WinRatingExample());

/// Selector bar and a responsive radio grid.
@Preview(
  name: 'Selector bar and a responsive radio grid',
  group: 'Windows',
  size: .new(640, 302),
)
Widget winModes() => const WinStartExample(child: WinModesExample());

/// Password, multiline input and numeric steps.
@Preview(
  name: 'Password, multiline input and numeric steps',
  group: 'Windows',
  size: .new(640, 352),
)
Widget winFieldsMore() => const WinStartExample(child: WinFieldsMoreExample());

/// Edit an address and record a shortcut.
@Preview(
  name: 'Edit an address and record a shortcut',
  group: 'Windows',
  size: .new(640, 310),
)
Widget winKeys() => const WinStartExample(child: WinKeysExample());

/// Drag a calendar range of up to seven days.
@Preview(
  name: 'Drag a calendar range of up to seven days',
  group: 'Windows',
  size: .new(640, 432),
)
Widget winRange() => const WinStartExample(child: WinRangeExample());

/// Switch between a color box and ring.
@Preview(
  name: 'Switch between a color box and ring',
  group: 'Windows',
  size: .new(640, 350),
)
Widget winSpectrum() => const WinStartExample(child: WinSpectrumExample());

/// Adaptive command bar with overflow.
@Preview(
  name: 'Adaptive command bar with overflow',
  group: 'Windows',
  size: .new(640, 226),
)
Widget winCommands() => const WinStartExample(child: WinCommandsExample());

/// Quick actions and a teaching tip.
@Preview(
  name: 'Quick actions and a teaching tip',
  group: 'Windows',
  size: .new(640, 392),
)
Widget winFlyout() => const WinStartExample(child: WinFlyoutExample());

/// Flip view, page numbers and dots.
@Preview(
  name: 'Flip view, page numbers and dots',
  group: 'Windows',
  size: .new(640, 348),
)
Widget winPager() => const WinStartExample(child: WinPagerExample());

/// Format the selection in a rich text editor.
@Preview(
  name: 'Format the selection in a rich text editor',
  group: 'Windows',
  size: .new(640, 300),
)
Widget winRich() => const WinStartExample(child: WinRichExample());

/// Share a selection across list and grid views.
@Preview(
  name: 'Share a selection across list and grid views',
  group: 'Windows',
  size: .new(640, 362),
)
Widget winLists() => const WinStartExample(child: WinListsExample());

/// Reorder a list by dragging.
@Preview(
  name: 'Reorder a list by dragging',
  group: 'Windows',
  size: .new(640, 274),
)
Widget winSort() => const WinStartExample(child: WinSortExample());

/// Select an interval and preview a point.
@Preview(
  name: 'Select an interval and preview a point',
  group: 'Windows',
  size: .new(640, 274),
)
Widget winSliders() => const WinStartExample(child: WinSlidersExample());

/// Zoom and pan a print preview.
@Preview(
  name: 'Zoom and pan a print preview',
  group: 'Windows',
  size: .new(640, 400),
)
Widget winZoom() => const WinStartExample(child: WinZoomExample());

/// Inspect text with a magnifier.
@Preview(
  name: 'Inspect text with a magnifier',
  group: 'Windows',
  size: .new(640, 236),
)
Widget winMagnifier() => const WinStartExample(child: WinMagnifierExample());

/// Enter or choose a preset.
@Preview(
  name: 'Enter or choose a preset',
  group: 'Windows',
  size: .new(640, 306),
)
Widget winSimpleCombo() => const WinStartExample(child: WinComboExample());

/// Commands and verification.
@Preview(
  name: 'Commands and verification',
  group: 'Windows',
  size: .new(640, 420),
)
Widget winTask() => const WinStartExample(child: WinTaskExample());

/// Tabs and scroll frames.
@Preview(name: 'Tabs and scroll frames', group: 'Windows', size: .new(640, 362))
Widget winWorkspace() => const WinStartExample(child: WinWorkspaceExample());

/// Reorder and lock tool bands.
@Preview(
  name: 'Reorder and lock tool bands',
  group: 'Windows',
  size: .new(640, 310),
)
Widget winRebar() => const WinStartExample(child: WinRebarExample());

/// First iOS button.
@Preview(name: 'First iOS button', group: 'iOS', size: .new(640, 184))
Widget iosStart() => const IosStartExample();

/// Keep the cart while switching between iOS 18 and iOS 26.
@Preview(name: 'iOS 18 and 26 buttons', group: 'iOS', size: .new(640, 280))
Widget iosButtons() => const IosButtonsExample();
