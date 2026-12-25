import 'dart:async' show Completer, Timer, scheduleMicrotask;

import 'package:core_widgets/core_widgets.dart';
import 'package:flutter/widgets.dart' as flutter show IgnorePointer;

import '../popup/overlay_transition.dart' show OverlayTransitions;

/// 非模态通知内容，可用 OverlayTransition 声明进退场，不需要管理 OverlayEntry。
typedef NoticeBuilder = Widget Function(BuildContext context, NoticeController notice);

/// 不抢占导航栈的临时浮层，供消息、轻提示等品牌组件共用生命周期。
abstract final class Notice {
  static final _pools = Expando<Set<NoticeController>>();

  /// 在根浮层展示内容，捕获调用处主题和排版方向，不请求或移动焦点。
  ///
  /// [builder] 得到整个浮层的可用空间，应自行对齐面板；面板外默认不拦截指针。
  /// [duration] 从首次挂载计时，0 表示一直保留。
  /// 同一 Overlay 内 [group] 相同的旧通知默认退场；不同分组互不影响。
  /// 内容里的 OverlayTransition 会统一等待退场完成后移除。
  static NoticeController show(
    BuildContext context, {
    required NoticeBuilder builder,
    Duration duration = const Duration(seconds: 3),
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
    final entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: flutter.IgnorePointer(
          ignoring: ignorePointer || notice.isClosing,
          child: RepaintBoundary(
            child: themes.wrap(
              Directionality(
                textDirection: direction,
                child: _NoticeHost(notice: notice, builder: builder),
              ),
            ),
          ),
        ),
      ),
    );
    notice._entry = entry;
    pool.add(notice);
    overlay.insert(entry);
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
    } else {
      // 退场仍可见但不能再触发旧内容的业务动作。
      _entry!.markNeedsBuild();
      _transitions.reverse().then((_) => _remove());
    }
    return closed;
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
