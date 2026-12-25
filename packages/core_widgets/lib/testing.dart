/// 仅供跨包回归测试观察排版和交互状态。应用请导入 `cores.dart` 或 `widgets.dart`。
/// 此入口随内部实现变化，不由任何组件库转导。
library;

export 'src/cores/div/style/internal/benchmark_probe.dart' show BenchmarkProbe;
export 'src/cores/div/style/state/state.dart' show DivState;
export 'src/cores/div/text/engine.dart' show TextEngine, TextStyleAdapter;
export 'src/cores/editable/document/edit_buffer.dart' show EditBuffer;
export 'src/cores/editable/document/flat_document.dart' show FlatDocument;
export 'src/cores/editable/input/ime_window.dart' show ImeWindow;
export 'src/cores/editable/rendering/layout.dart' show RenderEditableLayout;
export 'src/cores/editable/rendering/line.dart' show EditableLine, EditableScope, RenderEditableLine;
export 'src/cores/editable/rendering/placeholder.dart' show EditablePlaceholder, RenderEditablePlaceholder;
export 'src/cores/image/render/image.dart' show ElRenderImage;
export 'src/cores/selection/box/index.dart' show SelectionRectIndex;
export 'src/cores/selection/core/auto_scroll.dart'
    show SelectionAutoScrollMath, SelectionAutoScrollController, SelectionAutoScrollHost, SelectionScrollTarget;
export 'src/cores/selection/core/backend.dart'
    show
        SelectionActivation,
        SelectionBackend,
        SelectionHit,
        SelectionMenuRequest,
        SelectionSessionPolicy,
        SelectionUnit;
export 'src/cores/selection/core/core.dart'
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
export 'src/cores/selection/core/host.dart' show SelectionChromeUnitLayer, SelectionHost, selectionLensGeometry;
export 'src/cores/selection/core/magnifier_motion.dart' show SelectionMagnifierMotion;
export 'src/cores/selection/core/session.dart' show SelectionSession;
export 'src/cores/selection/docs/index.dart' show RenderSelectionView;
