import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../../../flutter_widgets.dart' show Element;
import '../../render/div.dart' show RenderDivStateAccess;
import '../dependency_scope.dart';
import 'build_dependency_phase.dart';

/// 引擎与组件渲染共用的状态位序。
enum DivState {
  /// 鼠标悬停。
  hovered,

  /// 指针或键盘的按压反馈。
  pressed,

  /// 节点自身拥有焦点。
  focused,

  /// 节点自身或后代拥有焦点。
  focusWithin,

  /// 禁用。
  disabled,

  /// 暗色模式。
  dark,

  /// 响应式断点：当前是否处于极小布局（<=320）。
  xs,

  /// 响应式断点：当前是否处于移动端布局（<=640）。
  sm,

  /// 响应式断点：当前是否处于平板布局（<=1024）。
  md,

  /// 响应式断点：当前是否处于桌面布局（<=1920）。
  lg,

  /// 响应式断点：当前是否处于超大桌面布局（<=2560）。
  xl,

  /// 节点自身拥有焦点且所属 View 已通过导航键开启焦点指示。
  /// 指针按下收起；程序聚焦、窗口恢复和普通文字输入不自行开启。
  ///
  /// 优先级紧邻 [focused] 之上（各链插槽定义）；bit 位在尾部只为保位稳定。
  focusVisible,

  /// 调用方控制的组件选中态，追加在末尾以保留既有状态位序。
  selected,
}

typedef _StateListenerEntry = ({VoidCallback listener, int mask});

/// 引擎内部的按位订阅，仅保存状态位和失效通知，不创建快照或变更对象。
@internal
final class DivStateSource {
  int _bits = 0;
  final List<_StateListenerEntry> _listeners = [];

  /// **读取即订阅** — build 依赖注册表：Element → (关心的位 mask, 登记帧标)。
  ///
  /// `Div.of(context)` 的状态 getter 读取时经 [dependOnBits] 登记单 bit
  /// 依赖；对应位翻转时 phase-safe 地 markNeedsBuild（[_notifyBuildDependents]）。
  /// 帧标语义（MediaQuery.sizeOf 同款心智）：同帧重复读取 OR 合并 mask，
  /// 跨帧首读**重置** mask——build 不再读取的位自动退订。
  Map<Element, (int, int)>? _buildDependents;
  Set<Element>? _pendingBuildDependents;

  /// 当前命令式监听和 build 读者关心的位。新增立即生效，重建时等读完再收缩。
  int _interest = 0;
  bool _shrinkPending = false;

  /// 监听者集合变化回调。供 Div render 层按需开启高频状态跟踪。
  @internal
  VoidCallback? onListenerPresenceChanged;

  /// 是否有任何监听者（含 build 依赖）。
  bool get hasListeners => _interest != 0;

  /// 是否存在关心指定状态的监听者（含 build 依赖）。
  bool hasListenerFor(DivState state) => (_interest & (1 << state.index)) != 0;

  void _setInterest(int mask) {
    if (_interest == mask) return;
    _interest = mask;
    onListenerPresenceChanged?.call();
  }

  /// 仅在读者删除或可能放弃旧位时扫描，未重建的读者仍保留上次登记。
  void _refreshInterest() {
    var mask = 0;
    for (final entry in _listeners) {
      mask |= entry.mask;
    }
    final map = _buildDependents;
    if (map != null) {
      for (final entry in map.values) {
        mask |= entry.$1;
      }
    }
    _setInterest(mask);
  }

  void _finishBuild(Duration _) {
    _shrinkPending = false;
    _refreshInterest();
  }

  /// **读取即订阅** — 登记 [element] 对 [bitMask] 位的 build 依赖。
  ///
  /// 由 `Div.of` 返回的 StyleContext 状态 getter 调用；render 层经
  /// [onListenerPresenceChanged] 感知 0↔1 临界，按需开启高频状态跟踪
  /// （hover/tap 等 dispatcher 门禁）。
  @internal
  void dependOnBits(Element element, int bitMask) {
    final map = _buildDependents ??= <Element, (int, int)>{};
    // 帧标取 currentSystemFrameTimeStamp：帧内稳定、逐帧递增、帧外读取保持
    // 上一帧值（currentFrameTimeStamp 在帧外会断言）。
    final frame = SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds;
    final existing = map[element];
    if (existing == null) {
      final scope = element.dependOnInheritedWidgetOfExactType<StyleDependencyScope>();
      assert(scope == null || identical(scope.host.stateSource, this), '状态依赖必须登记到最近视图自己的状态源。');
    }
    if (existing == null || existing.$2 != frame) {
      // 跨帧首读：重置 mask（旧订阅位随本帧真实读取面重建）。
      map[element] = (bitMask, frame);
      if (!_shrinkPending && existing != null && (existing.$1 & ~bitMask) != 0) {
        // 例如同次 build 先读 selected 再读 hasTap，不应在两次读取间取消按压。
        _shrinkPending = true;
        SchedulerBinding.instance.addPostFrameCallback(_finishBuild);
      }
    } else {
      map[element] = (existing.$1 | bitMask, frame);
    }
    _setInterest(_interest | bitMask);
  }

  /// 读者离树时释放 build 订阅，并关闭无人消费的状态跟踪。
  @internal
  void removeBuildDependent(Element dependent) {
    if (_buildDependents?.remove(dependent) == null) return;
    _pendingBuildDependents?.remove(dependent);
    if (!_shrinkPending) _refreshInterest();
  }

  /// 添加状态监听器。
  void addListener(VoidCallback listener, {Set<DivState>? states}) {
    final mask = states == null || states.isEmpty
        ? -1
        : states.fold<int>(0, (mask, state) => mask | (1 << state.index));
    _listeners.add((listener: listener, mask: mask));
    _setInterest(_interest | mask);
  }

  /// 移除状态监听器。
  void removeListener(VoidCallback listener) {
    final count = _listeners.length;
    // 实例方法每次取 tear-off 可产生新对象，按函数相等语义才能正确退订。
    _listeners.removeWhere((entry) => entry.listener == listener);
    if (count != _listeners.length && !_shrinkPending) _refreshInterest();
  }

  /// 使用 render 层 [DivState] bit 值同步状态。
  void updateNodeStateBits(int nextBits) {
    if (nextBits == _bits) return;

    final changedMask = _bits ^ nextBits;
    _bits = nextBits;
    _notifyBuildDependents(changedMask);
    if (!_hasImperativeListenerForMask(changedMask)) return;
    for (final entry in List<_StateListenerEntry>.of(_listeners)) {
      if ((entry.mask & changedMask) != 0) entry.listener();
    }
  }

  /// 命中的读者按构建边界同步标脏或延期，离树读者从登记表清除。
  void _notifyBuildDependents(int changedMask) {
    final map = _buildDependents;
    if (map == null || map.isEmpty) return;
    List<Element>? dead;
    map.forEach((element, entry) {
      if (!element.mounted) {
        (dead ??= <Element>[]).add(element);
        return;
      }
      if ((entry.$1 & changedMask) == 0) return;
      if (BuildDependencyPhase.canMarkDependent(element)) {
        _pendingBuildDependents?.remove(element);
        element.markNeedsBuild();
      } else {
        final pending = _pendingBuildDependents ??= _scheduleBuildDependentFlush();
        pending.add(element);
      }
    });
    dead?.forEach(removeBuildDependent);
  }

  Set<Element> _scheduleBuildDependentFlush() {
    final pending = <Element>{};
    BuildDependencyPhase.scheduleFlush((_) {
      _pendingBuildDependents = null;
      for (final element in pending) {
        if (element.mounted) element.markNeedsBuild();
      }
    });
    return pending;
  }

  /// 随渲染宿主销毁；已登记的帧末回调不再保留读者或通知旧宿主。
  void dispose() {
    onListenerPresenceChanged = null;
    _listeners.clear();
    _buildDependents = null;
    _pendingBuildDependents?.clear();
    _interest = 0;
  }

  bool _hasImperativeListenerForMask(int changedMask) => _listeners.any((entry) => (entry.mask & changedMask) != 0);
}
