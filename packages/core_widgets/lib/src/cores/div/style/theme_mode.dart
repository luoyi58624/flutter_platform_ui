import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart';

import '../../../../flutter_widgets.dart';

extension ThemeModeContextExt on BuildContext {
  /// 判断当前环境是否为暗色
  bool get isDark => ThemeModeProvider.isDark(this);
}

/// 向后代注入明暗与主题切换的统一过渡。
///
/// [data] 中未指定的字段逐项继承祖先。根作用域默认跟随平台明暗，使用 [Duration.zero]
/// 和 [Curves.linear]。注入内容支持 [InheritedTheme.captureAll]，
/// 浮层保留打开位置的明暗与过渡。
///
/// 声明 onDark 或跨越局部主题边界的 Div 订阅明暗；其余节点继承父级选表。
class ThemeModeProvider extends StatelessWidget {
  /// 创建主题作用域。
  const ThemeModeProvider({super.key, required this.data, required this.child});

  /// 当前作用域覆盖的主题配置。
  final ThemeModeData data;

  /// 使用此主题的子树。
  final Widget child;

  /// 优先读取主题作用域，再订阅平台明暗。环境缺失不能默认为亮色。
  static bool isDark(BuildContext context) => (maybeOf(context)?.brightness ?? _platformBrightness(context)) == .dark;

  /// 判断读者与提供变量的节点之间是否插入了局部明暗作用域。本身不订阅。
  @internal
  static bool crossesScope(BuildContext reader, BuildContext host) {
    final scope = reader.getElementForInheritedWidgetOfExactType<_ThemeModeScope>();
    if (scope != null) return !identical(scope, host.getElementForInheritedWidgetOfExactType<_ThemeModeScope>());
    return !identical(
      reader.getElementForInheritedWidgetOfExactType<MediaQuery>(),
      host.getElementForInheritedWidgetOfExactType<MediaQuery>(),
    );
  }

  static Brightness _platformBrightness(BuildContext context) =>
      MediaQuery.maybePlatformBrightnessOf(context) ??
      (throw FlutterError('读取明暗变体需要 ThemeModeProvider 或 MediaQuery。无 Widget 环境请使用 StyleEngin.resolveWith。'));

  /// 读取并订阅最近作用域补齐后的配置，没有作用域时返回 null。
  static ThemeModeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ThemeModeScope>()?.data;

  /// 最近作用域在当前帧切换明暗时返回其配置，否则返回 null；不登记依赖。
  ///
  /// 供未订阅明暗、但在切换帧内重建的组件沿用同一组过渡参数。首次挂载与只修改过渡参数都不算切换。
  static ThemeModeData? switchingOf(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<_ThemeModeScope>() as _ThemeModeElement?;
    return element != null && element._switching ? element.data : null;
  }

  @override
  Widget build(BuildContext context) {
    return _ThemeModeScope(data: data._resolve(context), child: child);
  }
}

/// 局部主题配置，null 表示继承。
@immutable
class ThemeModeData {
  const ThemeModeData({this.brightness, this.duration, this.curve});

  /// 当前作用域的亮度。
  final Brightness? brightness;

  /// 主题切换的统一过渡时长。
  final Duration? duration;

  /// 主题切换的统一过渡曲线。
  final Curve? curve;

  /// 使用 [other] 中非空的字段覆盖当前配置。
  ThemeModeData merge(ThemeModeData other) => ThemeModeData(
    brightness: other.brightness ?? brightness,
    duration: other.duration ?? duration,
    curve: other.curve ?? curve,
  );

  ThemeModeData _resolve(BuildContext context) {
    // 完整配置无需订阅祖先，只有未指定明暗的根作用域才读取平台。
    if (brightness != null && duration != null && curve != null) return this;
    final inherited = ThemeModeProvider.maybeOf(context);
    if (inherited != null) return inherited.merge(this);
    return ThemeModeData(
      brightness: brightness ?? ThemeModeProvider._platformBrightness(context),
      duration: duration ?? Duration.zero,
      curve: curve ?? Curves.linear,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeModeData && brightness == other.brightness && duration == other.duration && curve == other.curve;

  @override
  int get hashCode => Object.hash(brightness, duration, curve);
}

class _ThemeModeScope extends InheritedTheme {
  const _ThemeModeScope({required this.data, required super.child});

  final ThemeModeData data;

  @override
  Widget wrap(BuildContext context, Widget child) => _ThemeModeScope(data: data, child: child);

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

  ThemeModeData get data => (widget as _ThemeModeScope).data;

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
