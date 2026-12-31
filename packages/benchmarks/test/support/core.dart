/// 复用 Core 的测试宿主和计数探针，基准不得直接依赖其他包的 lib/src。
library;

export '../../../core_widgets/test/src/cores/div/support/el_test_app.dart' show ElTestApp;
export '../../../core_widgets/test/src/cores/div/support/text_work.dart' show ObservedTextEngine, TextWork;
export '../../../core_widgets/test/support/layout.dart' show MountedSliver, TestBox, TestFrame;
export '../../../core_widgets/test/testing.dart'
    show BenchmarkProbe, DivElementTestAccess, EmptyWidget, RenderSelectionView, TextEngine, selectionParticipantOf;
