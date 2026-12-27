/// 焦点、快捷键、触觉反馈和视口边界等基础能力。
library;

export 'src/foundation/focus/focus.dart' show FocusReason, FocusUtil, FocusVisibility;
export 'src/foundation/shortcut/shortcut.dart' show Shortcut;
export 'src/foundation/haptics.dart' show TouchHaptics;
export 'src/foundation/viewport_bounds.dart' show ViewportBounds;

// 虚拟视口与表格共用的行高索引。
export 'src/foundation/extent_index.dart' show ExtentIndex;
