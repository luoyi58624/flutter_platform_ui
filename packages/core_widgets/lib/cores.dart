/// 渲染、布局、交互、浮层、文本编辑与选区协议。不安装任何品牌组件。
/// 需要 Text、PageView 等独立组件时，直接导入 `package:core_widgets/widgets.dart`。
library;

export 'src/cores/component/index.dart';
export 'src/cores/div/index.dart';
export 'src/cores/editable/index.dart';
export 'src/cores/floating_toolbar/index.dart' show FloatingToolbar, FloatingToolbarBuilder, FloatingToolbarInteraction;
export 'src/cores/icon/index.dart';
export 'src/cores/image/index.dart' show Image, ImageLoadInfo;
export 'src/cores/magnifier/index.dart';
export 'src/cores/menu/index.dart';
export 'src/cores/popup/index.dart';
export 'src/cores/progress/index.dart';
export 'src/cores/scroll/index.dart';
export 'src/cores/selection/index.dart';
export 'src/cores/selection_handle/index.dart';
export 'src/cores/stack/index.dart';

export 'extensions.dart';
export 'flutter_widgets.dart';
export 'src/foundation/focus/focus.dart' show FocusReason, FocusUtil, FocusVisibility;
export 'src/foundation/shortcut/shortcut.dart' show Shortcut;
export 'src/foundation/platform.dart' show PlatformFamily;
export 'src/foundation/haptics.dart' show TouchHaptics;
export 'src/foundation/viewport_bounds.dart' show ViewportBounds;
