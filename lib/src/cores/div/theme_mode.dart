import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// 向后代注入明暗与主题切换的统一过渡。
///
/// [data] 中未指定的字段逐项继承祖先。根作用域默认跟随平台明暗，使用 [Duration.zero]
/// 和 [Curves.linear]。注入内容支持 [InheritedTheme.captureAll]，
/// 浮层保留打开位置的明暗与过渡。
///
/// [ElView] 只在样式声明 onDark 变体时订阅明暗；切换当帧内重建的视图按 [switchingOf] 统一过渡。
class ElThemeMode extends StatelessWidget {
  /// 创建主题作用域。
  const ElThemeMode({super.key, required this.data, required this.child});

  /// 当前作用域覆盖的主题配置。
  final ElThemeModeData data;

  /// 使用此主题的子树。
  final Widget child;

  /// 当前主题是否为暗色
  static bool isDark(BuildContext context) =>
      (ElThemeMode.maybeOf(context)?.brightness ??
          MediaQuery.platformBrightnessOf(context)) ==
      .dark;

  /// 读取并订阅最近作用域补齐后的配置，没有作用域时返回 null。
  static ElThemeModeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ThemeModeScope>()?.data;

  /// 最近作用域在当前帧切换明暗时返回其配置，否则返回 null；不登记依赖。
  ///
  /// 供未订阅明暗、但在切换帧内重建的组件沿用同一组过渡参数。首次挂载与只修改过渡参数都不算切换。
  static ElThemeModeData? switchingOf(BuildContext context) {
    final element =
        context.getElementForInheritedWidgetOfExactType<_ThemeModeScope>()
            as _ThemeModeElement?;
    return element != null && element._switching ? element.data : null;
  }

  @override
  Widget build(BuildContext context) {
    return _ThemeModeScope(data: data._resolve(context), child: child);
  }
}

/// 局部主题配置，null 表示继承。
@immutable
class ElThemeModeData {
  const ElThemeModeData({this.brightness, this.duration, this.curve});

  /// 当前作用域的亮度。
  final Brightness? brightness;

  /// 主题切换的统一过渡时长。
  final Duration? duration;

  /// 主题切换的统一过渡曲线。
  final Curve? curve;

  /// 使用 [other] 中非空的字段覆盖当前配置。
  ElThemeModeData merge(ElThemeModeData other) => ElThemeModeData(
    brightness: other.brightness ?? brightness,
    duration: other.duration ?? duration,
    curve: other.curve ?? curve,
  );

  ElThemeModeData _resolve(BuildContext context) {
    // 完整配置无需订阅祖先，只有未指定明暗的根作用域才读取平台。
    if (brightness != null && duration != null && curve != null) return this;
    final inherited = ElThemeMode.maybeOf(context);
    if (inherited != null) return inherited.merge(this);
    return ElThemeModeData(
      brightness: brightness ?? MediaQuery.platformBrightnessOf(context),
      duration: duration ?? Duration.zero,
      curve: curve ?? Curves.linear,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElThemeModeData &&
          brightness == other.brightness &&
          duration == other.duration &&
          curve == other.curve;

  @override
  int get hashCode => Object.hash(brightness, duration, curve);
}

class _ThemeModeScope extends InheritedTheme {
  const _ThemeModeScope({required this.data, required super.child});

  final ElThemeModeData data;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      _ThemeModeScope(data: data, child: child);

  @override
  bool updateShouldNotify(_ThemeModeScope oldWidget) => data != oldWidget.data;

  @override
  InheritedElement createElement() => _ThemeModeElement(this);
}

// 切换标记只保留到当前帧结束。
class _ThemeModeElement extends InheritedElement {
  _ThemeModeElement(_ThemeModeScope super.widget);

  bool _switching = false;
  bool _clearScheduled = false;

  ElThemeModeData get data => (widget as _ThemeModeScope).data;

  @override
  void updated(_ThemeModeScope oldWidget) {
    // 先置位再通知读者，读者在同一帧重建时即可读到切换状态。
    if (data.brightness != oldWidget.data.brightness) _markSwitching();
    super.updated(oldWidget);
  }

  void _markSwitching() {
    _switching = true;
    if (_clearScheduled) return;
    _clearScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _clearScheduled = false;
        _switching = false;
      })
      // 帧外构建时补一帧，保证标记被清除；帧内调用不会额外排帧。
      ..ensureVisualUpdate();
  }
}
