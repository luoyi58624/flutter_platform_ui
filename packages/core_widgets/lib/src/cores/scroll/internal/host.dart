part of '../position.dart';

/// 观察下一层滚动宿主。不跨内嵌滚动区，不转发系统的滚动通知。
class ScrollObserver extends InheritedWidget {
  const ScrollObserver({super.key, this.onDimensions, this.onScroll, required super.child});

  /// 布局完成后读取实际尺寸。双轴视口各报告一次。
  final ValueChanged<ScrollHostPosition>? onDimensions;

  /// 用户或程序实际改变偏移时调用，不在布局期间发送。
  final ValueChanged<ScrollHostPosition>? onScroll;

  @override
  bool updateShouldNotify(ScrollObserver oldWidget) =>
      onScroll != oldWidget.onScroll || onDimensions != oldWidget.onDimensions;
}

/// 单轴、双轴、分页复用一份手势和运动生命周期。只把数值约束交给内容视口。
class ScrollHost extends StatefulWidget {
  const ScrollHost({
    super.key,
    this.driver,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.secondary,
    this.crossDirection,
    required this.direction,
    required this.builder,
    required this.physics,
    this.restorationId,
    this.adjust,
    this.pinToEnd = false,
    this.keyboard = false,
    required this.behavior,
    this.dragStart = .start,
    this.hitTest = .opaque,
    this.dismiss,
    this.semanticChildCount,
    this.page,
  });

  final ScrollDriver? driver, secondary;
  final double initialPixels;
  final bool keepOffset;
  final AxisDirection direction;
  final AxisDirection? crossDirection;
  final ScrollPhysics physics;
  final bool pinToEnd, keyboard;
  final ScrollBehavior behavior;
  final DragStartBehavior dragStart;
  final HitTestBehavior hitTest;
  final ScrollViewKeyboardDismissBehavior? dismiss;
  final int? semanticChildCount;

  /// 仅用于分页。保存逻辑页码而不是像素，换宽度重新进入仍是同一页。
  final ({int initial, double extent})? page;
  final String? restorationId;
  final double Function(ScrollHostPosition, double)? adjust;
  final Widget Function(
    BuildContext context,
    ScrollHostPosition main,
    ScrollHostPosition? cross,
    Set<PointerDeviceKind> devices,
    Key key,
  )
  builder;

  @override
  State<ScrollHost> createState() => _HostState();
}

class _HostState extends ScrollHostState<ScrollHost> {
  @override
  ScrollHost configureHost() => widget;
}

/// 单轴 State 与分页、双轴等专用宿主共用此生命周期。一份配置只创建一组位置与输入。
abstract class ScrollHostState<T extends StatefulWidget> extends State<T>
    with TickerProviderStateMixin, RestorationMixin {
  late ScrollHost _host;

  /// 只读取配置，不把另一个 StatefulWidget 挂进正文树。
  @protected
  ScrollHost configureHost();

  /// 宿主底层位置，供交互与布局协议使用。
  @internal
  ScrollHostPosition get position => _main;

  final _viewKey = GlobalKey();
  final _saved = RestorableDouble(0);
  // 只为显式参与 Tab 遍历的主滚动区保留焦点节点。
  FocusNode? _keyboard;
  ScrollDriver? _own, _ownCross;
  ScrollDriver get _driver =>
      _host.driver ?? (_own ??= ScrollDriver(initialPixels: _host.initialPixels, keepOffset: _host.keepOffset));
  ScrollDriver get _secondary => _host.secondary ?? (_ownCross ??= ScrollDriver());
  late final _main = ScrollHostPosition._(context, this, _driver, _host.direction, _host.physics);
  late final _cross = _host.crossDirection == null
      ? null
      : ScrollHostPosition._(context, this, _secondary, _host.crossDirection!, _host.physics);
  late _ScrollInput _input = _ScrollInput(_main, _cross);
  bool _loaded = false;
  ScrollObserver? _observer;

  double get _unit => _host.page?.extent ?? 1;

  void _changed() => _observer?.onScroll?.call(_main);
  void _pan() => _observer?.onScroll?.call(_cross!);
  void _range() => _observer?.onDimensions?.call(_main);
  void _width() => _observer?.onDimensions?.call(_cross!);

  @override
  String? get restorationId => _host.restorationId;

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    final stored = bucket?.contains('pixels') ?? false;
    registerForRestoration(_saved, 'pixels');
    if (stored) {
      _main.correctBy(_saved.value * _unit - _main.pixels);
      _loaded = true;
    }
  }

  bool _started = false;

  @override
  void didUpdateWidget(T oldWidget) {
    final previous = _unit;
    _host = configureHost();
    super.didUpdateWidget(oldWidget);
    if (_unit != previous) _main.correctBy(_main.pixels / previous * _unit - _main.pixels);
  }

  @override
  void didChangeDependencies() {
    _host = configureHost();
    if (!_started) {
      _started = true;
      if (_host.page case final page?) _main.correctBy(page.initial * page.extent);
      _main.isScrollingNotifier.addListener(_save);
      _cross?.isScrollingNotifier.addListener(_save);
    }
    super.didChangeDependencies();
    final next = context.dependOnInheritedWidgetOfExactType<ScrollObserver>();
    if ((_observer?.onScroll != null) != (next?.onScroll != null)) {
      if (next?.onScroll == null) {
        _main.removeListener(_changed);
        _cross?.removeListener(_pan);
      } else {
        _main.addListener(_changed);
        _cross?.addListener(_pan);
      }
    }
    if ((_observer?.onDimensions != null) != (next?.onDimensions != null)) {
      if (next?.onDimensions == null) {
        _main.dimensions.removeListener(_range);
        _cross?.dimensions.removeListener(_width);
      } else {
        _main.dimensions.addListener(_range);
        _cross?.dimensions.addListener(_width);
      }
    }
    _observer = next;
    if (!_loaded) {
      _loaded = true;
      final cross = _cross;
      if (!_driver.keepOffset && cross?.driver.keepOffset != true) return;
      final saved = PageStorage.maybeOf(context)?.readState(context);
      if (saved is double && cross == null) _main.correctBy(saved * _unit - _main.pixels);
      if (saved is Offset && cross != null) {
        if (_driver.keepOffset) _main.correctBy(saved.dy - _main.pixels);
        if (cross.driver.keepOffset) cross.correctBy(saved.dx - cross.pixels);
      }
    }
  }

  /// 双轴视口只对应一个 PageStorageKey。等最后一轴停稳后一起保存，防止相互覆盖。
  void _save() {
    final cross = _cross;
    if (!mounted || _main.isScrollingNotifier.value || cross?.isScrollingNotifier.value == true) return;
    // 卸载正文时会取消尚未抬起的指针。宿主此时仍 mounted，但已不能再查找 PageStorage。
    if (_viewKey.currentContext == null) return;
    final value = _main.pixels / _unit;
    if (_driver.keepOffset || cross?.driver.keepOffset == true) {
      PageStorage.maybeOf(context)?.writeState(
        context,
        cross == null
            ? value
            : Offset(
                cross.driver.keepOffset ? cross.pixels : cross.driver.initialPixels,
                _driver.keepOffset ? value : _driver.initialPixels,
              ),
      );
    }
    if (!restorePending) _saved.value = value;
  }

  @override
  Widget build(BuildContext context) {
    if (_main.axisDirection != _host.direction) {
      _input.dispose();
      _main.stop();
      _main._measured = false;
      _input = _ScrollInput(_main, _cross);
    }
    final behavior = _host.behavior;
    final devices = behavior.dragDevices;
    _main
      .._bind(_driver)
      ..axisDirection = _host.direction
      .._primary = _host.keyboard
      .._physics = _host.physics
      .._modifiers = behavior.pointerAxisModifiers
      ..semanticChildCount = _host.semanticChildCount
      .._pinToEnd = _host.pinToEnd
      .._adjust = _host.adjust;
    _cross
      ?.._bind(_secondary)
      ..axisDirection = _host.crossDirection!
      .._physics = _host.physics
      .._modifiers = behavior.pointerAxisModifiers;
    _input.dismissKeyboard = _host.dismiss == .onDrag;
    final body = ScrollScope(
      main: _main,
      cross: _cross,
      child: Div(
        focusNode: _host.keyboard ? (_keyboard ??= FocusNode()) : null,
        event: _input.event(
          devices,
          keyboard: _host.keyboard,
          axis: _main.axis,
          behavior: _host.hitTest == .translucent ? .translucent : .deferToChild,
          dragStartBehavior: _host.dragStart,
          gestureSettings: MediaQuery.maybeGestureSettingsOf(context),
        ),
        child: Builder(builder: (context) => _host.builder(context, _main, _cross, devices, _viewKey)),
      ),
    );
    return _observer?.onDimensions == null && _observer?.onScroll == null ? body : ScrollObserver(child: body);
  }

  @override
  void dispose() {
    _main.isScrollingNotifier.removeListener(_save);
    _cross?.isScrollingNotifier.removeListener(_save);
    _input.dispose();
    _main.dispose();
    _cross?.dispose();
    _keyboard?.dispose();
    _own?.dispose();
    _ownCross?.dispose();
    _saved.dispose();
    super.dispose();
  }
}
