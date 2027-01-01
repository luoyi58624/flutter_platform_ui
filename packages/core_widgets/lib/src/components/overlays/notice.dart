import 'dart:async' show Completer, Timer, scheduleMicrotask;
import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;

import '../navigation/scaffold.dart' show Scaffold;
import 'overlay_transition.dart' show OverlayTransitions;

/// 非模态通知内容，可用 OverlayTransition 声明进退场，不需要管理 OverlayEntry。
typedef NoticeBuilder = Widget Function(BuildContext context, NoticeController notice);

/// 不抢占导航栈的临时浮层，供消息、轻提示等品牌组件共用生命周期。
abstract final class Notice {
  static final _pools = Expando<Set<NoticeController>>();

  static final _heights = Expando<ValueNotifier<double>>();
  static final _heightScheduled = Expando<bool>();

  /// 由 [NoticeController.bottom] 停靠的通知所占高度，供同一浮层里的其他内容避让。
  static ValueListenable<double> bottomHeightOf(OverlayState overlay) => _heights[overlay] ??= ValueNotifier(0);

  /// 在根浮层展示内容，捕获调用处主题和排版方向，不请求或移动焦点。
  ///
  /// [builder] 得到整个浮层的可用空间，应自行对齐面板；面板外默认不拦截指针。
  /// [duration] 从首次挂载计时，0 表示一直保留。
  /// 同一 Overlay 内 [group] 相同的旧通知默认退场；不同分组互不影响。
  /// 内容里的 OverlayTransition 会统一等待退场完成后移除。
  static NoticeController show(
    BuildContext context, {
    required NoticeBuilder builder,
    Duration duration = const .new(seconds: 3),
    Object group = Notice,
    bool replacePrevious = true,
    bool rootOverlay = true,
    bool ignorePointer = false,
  }) {
    assert(!duration.isNegative);
    final overlay = Overlay.of(context, rootOverlay: rootOverlay);
    final pool = _pools[overlay] ??= {};
    if (replacePrevious) {
      for (final previous in pool.toList()) {
        if (previous.group == group) previous.close();
      }
    }
    final notice = NoticeController._(overlay, group, duration, pool);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    final direction = Directionality.of(context);
    // 退场时只更新交互边界；不要再次调用可能依赖已卸载页面的业务 builder。
    final content = themes.wrap(
      Directionality(
        textDirection: direction,
        child: _NoticeHost(notice: notice, builder: builder),
      ),
    );
    final entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        ignoring: ignorePointer || notice.isClosing,
        child: RepaintBoundary(
          child: ExcludeFocus(
            excluding: ignorePointer || notice.isClosing,
            child: ExcludeSemantics(excluding: notice.isClosing, child: content),
          ),
        ),
      ),
    );
    notice._entry = entry;
    pool.add(notice);
    overlay.insert(entry);
    // 插入和首次构建之间可能销毁整个 Overlay，未挂载的宿主不会收到 dispose。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (notice._entry != null && !entry.mounted) notice._remove();
    });
    return notice;
  }

  /// 关闭指定 Overlay 的全部通知；传 [group] 只关闭对应分组。
  static Future<void> closeAll(BuildContext context, {Object? group, bool rootOverlay = true}) async {
    final overlay = Overlay.of(context, rootOverlay: rootOverlay);
    final notices = _pools[overlay]?.toList() ?? const <NoticeController>[];
    await Future.wait([
      for (final notice in notices)
        if (group == null || notice.group == group) notice.close(),
    ]);
  }
}

/// 一条通知的关闭句柄，无需调用方 dispose；浮层销毁时自动结束 closed。
final class NoticeController {
  NoticeController._(this.overlay, this.group, this._duration, this._pool);

  /// 所属浮层，可用于监听页面底栏等浮层级布局信息。
  final OverlayState overlay;

  /// 分组标识，替换与批量关闭只影响同组通知。
  final Object group;
  final Duration _duration;
  Set<NoticeController>? _pool;
  final _transitions = OverlayTransitions();
  final _closed = Completer<void>();
  OverlayEntry? _entry;
  Timer? _timer;
  bool _closing = false;

  double _height = 0;

  /// 靠底居中并登记占用高度。[inset] 为面板自带、不需要其他通知避让的空白。
  /// 底栏已含安全区，与键盘同从屏幕底端起算，只取三者最大值，不计入通知高度。
  Widget bottom({required Widget child, double inset = 0}) => ValueListenableBuilder(
    valueListenable: Scaffold.footerHeightOf(overlay),
    builder: (context, footer, child) {
      final safe = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
      final keyboard = MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0;
      return Padding(
        padding: .only(left: safe.left, right: safe.right, bottom: math.max(footer, math.max(safe.bottom, keyboard))),
        child: child,
      );
    },
    child: CustomSingleChildLayout(delegate: _BottomNotice(this, inset), child: child),
  );

  // 同一浮层的多条通知可能一起换行或退场，每帧只汇总一次最终高度。
  void _report(double height) {
    if (_height == height || isClosed) return;
    _height = height;
    if (Notice._heightScheduled[overlay] == true) return;
    Notice._heightScheduled[overlay] = true;
    final heights = Notice._heights[overlay] ??= ValueNotifier(0);
    final pool = _pool!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Notice._heightScheduled[overlay] = null;
      heights.value = pool.fold<double>(0, (h, n) => math.max(h, n._height));
    });
  }

  /// 已经开始退场，不再接受重复关闭。
  bool get isClosing => _closing;

  /// 已从浮层移除，或所属浮层已销毁。
  bool get isClosed => _closed.isCompleted;

  /// 退场并移除后完成，重复读取和重复 close 均复用同一个 Future。
  Future<void> get closed => _closed.future;

  /// 取消定时任务并播放内容中的退场动画；挂载前关闭立即移除。
  Future<void> close() {
    if (_closing || isClosed) return closed;
    _closing = true;
    _timer?.cancel();
    if (_entry?.mounted != true) {
      _remove();
    } else if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      // 所属页面可能正在 dispose，锁树期间不能标脏另一个 OverlayEntry。
      WidgetsBinding.instance.addPostFrameCallback((_) => _exit());
    } else {
      _exit();
    }
    return closed;
  }

  void _exit() {
    if (isClosed) return;
    _entry!.markNeedsBuild();
    _transitions.reverse().then((_) => _remove());
  }

  void _start() {
    if (!_closing && !isClosed && _duration > Duration.zero) _timer = Timer(_duration, close);
  }

  /// 移除和销毁各做一次，兼容挂载前关闭、正常退场与整棵 Overlay 销毁。
  void _remove() {
    final entry = _entry;
    _entry = null;
    if (entry != null) {
      entry.remove();
      entry.dispose();
    }
    _finish();
  }

  void _finish() {
    _timer?.cancel();
    _timer = null;
    _report(0);
    _pool?.remove(this);
    _pool = null;
    if (!isClosed) _closed.complete();
  }

  /// 根浮层卸载时先停止计时和释放等待，再离开卸载阶段清理 Entry。
  void _hostDisposed() {
    _finish();
    if (_entry != null) scheduleMicrotask(_remove);
  }
}

class const _NoticeHost({required final NoticeController notice, required final NoticeBuilder builder})
    extends StatefulWidget {
  @override
  State<_NoticeHost> createState() => _NoticeHostState();
}

class _NoticeHostState extends State<_NoticeHost> {
  @override
  void initState() {
    super.initState();
    widget.notice._start();
  }

  @override
  Widget build(BuildContext context) =>
      widget.notice._transitions.wrap(Builder(builder: (context) => widget.builder(context, widget.notice)));

  @override
  void dispose() {
    widget.notice._hostDisposed();
    super.dispose();
  }
}

/// 直接复用居中布局得到的子节点尺寸，不重测文案，不监听每一帧滑入动画。
class const _BottomNotice(final NoticeController notice, final double inset) extends SingleChildLayoutDelegate {
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    notice._report(math.max(0, childSize.height - inset));
    return Offset((size.width - childSize.width) / 2, size.height - childSize.height);
  }

  @override
  bool shouldRelayout(_BottomNotice oldDelegate) => notice != oldDelegate.notice || inset != oldDelegate.inset;
}
