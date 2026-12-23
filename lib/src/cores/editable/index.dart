import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../components/index.dart' show ElComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart';
import '../div/keep_focus.dart' show KeepFocusScope;
import '../div/render/view.dart' show ElRenderView, ViewStateRenderAccess;
import '../div/style/cascade/tick.dart' show CascadeTick;
import '../scroll/index.dart' show ElScroll, ElSliverList, ElSliverRecyclerController;
import '../scroll/internal/two_axis_scroll.dart' show TwoAxisScroll;
import '../scroll/internal/viewport.dart' show ScrollViewport;
import '../selection/core/core.dart'
    show
        SelectionActions,
        SelectionBoundary,
        SelectionEndpointsInfo,
        SelectionHandleEndpoint,
        SelectionHandleSide,
        SelectionIsland,
        SelectionLineGeometry,
        SelectionMagnifierFocus,
        SelectionParticipant,
        SelectionParticipantHost,
        SelectionScrollTarget,
        SelectionTextBoundary,
        resolveSelectionColors,
        ElSelectionAutoScrollConfig,
        touchLongPressDelay,
        selectionGestureCanStartFrom;
import '../selection/core/geometry.dart';
import '../selection/core/host.dart';
import '../selection/core/selection_path.dart' show roundedSelectionPath;
import '../selection/core/session.dart';
import '../selection/docs/index.dart' show ElDocsSelection, RenderSelectionView;
import 'document/document.dart';
import 'document/edit_buffer.dart';
import 'document/flat_document.dart';
import 'rendering/inline.dart';
import 'rendering/line.dart';
import 'rendering/placeholder.dart';
import 'selection/navigation.dart';
import 'selection/selection.dart';
import 'style.dart';

export 'rendering/inline.dart' show EditableInlineRules;
export 'rendering/line.dart' show EditableSpanBuilder;
export 'style.dart' show ElCaretBlink, ElCaretStyle;

part 'caret/blink.dart';
part 'caret/motion.dart';
part 'input/actions.dart';
part 'input/ime.dart';
part 'input/geometry.dart';
part 'input/keyboard.dart';
part 'input/pointer.dart';
part 'rendering/layout.dart';
part 'rendering/semantics.dart';
part 'selection/backend.dart';
part 'view.dart';
part 'state.dart';

/// 用户输入规则，只作用于用户输入。
typedef EditableInputRules = ({int? maxLength, List<TextInputFormatter> inputFormatters});
