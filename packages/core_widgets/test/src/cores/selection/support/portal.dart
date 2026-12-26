import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';

/// 为业务测试提供官方 OverlayPortal 浮层，保留原位正文。
class ElTestPortal extends StatefulWidget {
  /// 创建单浮层测试槽。
  const ElTestPortal({super.key, required this.child});

  /// 浮层触发物所在的正文。
  final Widget child;

  /// 查找正文所属的测试槽。
  static ElTestPortalState of(BuildContext context) => context.findAncestorStateOfType<ElTestPortalState>()!;

  /// 读取承载当前内容的面板状态，退场时通知选区装饰立即退出。
  static bool isOpenOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PanelScope>()?.isOpen ?? true;

  @override
  State<ElTestPortal> createState() => ElTestPortalState();
}

/// 测试面板的挂载、焦点与可控退场入口。
class ElTestPortalState extends State<ElTestPortal> with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _scope = FocusScopeNode(debugLabel: 'ElTestPortal');
  late final _animation = AnimationController(vsync: this, duration: Duration.zero);
  WidgetBuilder _builder = (_) => const Div(style: Style(width: 0, height: 0));
  AlignmentGeometry _align = Alignment.center;
  Offset _offset = Offset.zero;
  FocusNode? _previousFocus;
  bool _escape = false;
  bool _open = false;

  /// 面板是否打开，退场期间为 false。
  bool get isOpen => mounted && _open;

  /// 配置并打开面板，嵌套浮层的寿命随声明式子树管理。
  ElTestPortalState show({
    required WidgetBuilder builder,
    AlignmentGeometry align = Alignment.center,
    Offset offset = Offset.zero,
    Duration exitDuration = Duration.zero,
    bool captureFocus = true,
    bool closeOnEscape = false,
  }) {
    if (!_scope.hasFocus) _previousFocus = FocusManager.instance.primaryFocus;
    setState(() {
      _builder = builder;
      _align = align;
      _offset = offset;
      _escape = closeOnEscape;
      _open = true;
    });
    _animation.reverseDuration = exitDuration;
    _animation.value = 1;
    _portal.show();
    if (captureFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open && _scope.context != null) _scope.requestFocus();
      });
    }
    return this;
  }

  /// 立即停止交互，退场时间结束后移除面板。
  void close() {
    if (!mounted || !_open) return;
    if (_scope.hasFocus) {
      _scope.unfocus();
      if (_previousFocus?.context != null) _previousFocus!.requestFocus();
    }
    setState(() => _open = false);
    _animation.reverse();
    if (_animation.isDismissed) _portal.hide();
  }

  @override
  void initState() {
    super.initState();
    _animation.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && !_open) _portal.hide();
    });
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {if (_open && _escape) const SingleActivator(LogicalKeyboardKey.escape): close},
    child: OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) => Div(
        style: Style(alignment: _align),
        child: Div(
          style: Style(transform: Transform.translate(_offset.dx, _offset.dy)),
          child: Div(
            style: Style(pointerEvents: !_open ? .none : .auto),
            child: ExcludeSemantics(
              excluding: !_open,
              child: FocusScope(
                node: _scope,
                canRequestFocus: _open,
                descendantsAreFocusable: _open,
                child: FadeTransition(
                  opacity: _animation,
                  child: _PanelScope(
                    isOpen: _open,
                    child: Builder(builder: (context) => ElTestPortal(child: _builder(context))),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      child: widget.child,
    ),
  );

  @override
  void dispose() {
    _open = false;
    _animation.dispose();
    _scope.dispose();
    super.dispose();
  }
}

class _PanelScope extends InheritedWidget {
  const _PanelScope({required this.isOpen, required super.child});

  final bool isOpen;

  @override
  bool updateShouldNotify(_PanelScope oldWidget) => isOpen != oldWidget.isOpen;
}
