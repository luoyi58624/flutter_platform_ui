/// 仅供跨包回归测试观察排版和交互状态。应用请导入 `cores.dart` 或 `widgets.dart`。
/// 此入口随内部实现变化，不由任何组件库转导。
library;

export 'package:core_widgets/src/foundation/benchmark_probe.dart' show BenchmarkProbe;
export 'package:core_widgets/src/cores/div/element/element.dart' show DivElementTestAccess;
export 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivBinding, RenderDivTestAccess;
export 'package:core_widgets/src/cores/div/style/engin/bit_mask.dart' show FieldMask;
export 'package:core_widgets/src/styles/style/style.dart' show DivState;
export 'package:core_widgets/src/cores/div/text/engine.dart' show TextEngine, TextStyleAdapter;
export 'package:core_widgets/src/cores/editable/document/edit_buffer.dart' show EditBuffer;
export 'package:core_widgets/src/cores/editable/document/flat_document.dart' show FlatDocument;
export 'package:core_widgets/src/cores/editable/input/ime_window.dart' show ImeWindow;
export 'package:core_widgets/src/cores/editable/rendering/layout.dart' show RenderEditableLayout;
export 'package:core_widgets/src/cores/editable/rendering/line.dart'
    show EditableLine, EditableScope, RenderEditableLine;
export 'package:core_widgets/src/cores/editable/rendering/placeholder.dart'
    show EditablePlaceholder, RenderEditablePlaceholder;
export 'package:core_widgets/src/cores/image/render/image.dart' show ElRenderImage;
export 'package:core_widgets/src/cores/selection/box/index.dart' show SelectionRectIndex;
export 'package:core_widgets/src/cores/selection/core/auto_scroll.dart'
    show SelectionAutoScrollMath, SelectionAutoScrollController, SelectionAutoScrollHost, SelectionScrollTarget;
export 'package:core_widgets/src/cores/selection/core/backend.dart'
    show
        SelectionActivation,
        SelectionBackend,
        SelectionHit,
        SelectionMenuRequest,
        SelectionSessionPolicy,
        SelectionUnit;
export 'package:core_widgets/src/cores/selection/core/core.dart'
    show
        SelectionChromeSlotHost,
        OnSelectionPaint,
        OnSelectionPaintMemo,
        SelectionActions,
        SelectionContentKind,
        SelectionDragKind,
        SelectionEndpointsInfo,
        SelectionHandleEndpoint,
        SelectionHandleGeometry,
        SelectionHandleSide,
        SelectionIsland,
        SelectionLineGeometry,
        SelectionMagnifierFocus,
        SelectionParticipant,
        extractOnSelectionPaint,
        selectionHandleVisualKey,
        selectionParticipantOf,
        selectionParticipantsOf,
        selectionToolbarKey;
export 'package:core_widgets/src/cores/selection/core/host.dart'
    show SelectionChromeUnitLayer, SelectionHost, selectionLensGeometry;
export 'package:core_widgets/src/cores/selection/core/magnifier_motion.dart' show SelectionMagnifierMotion;
export 'package:core_widgets/src/cores/selection/core/session.dart' show SelectionSession;
export 'package:core_widgets/src/cores/selection/docs/index.dart' show RenderSelectionView;
export 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
