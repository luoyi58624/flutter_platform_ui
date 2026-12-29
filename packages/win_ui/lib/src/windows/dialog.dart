import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show Dialog, InputState;
import 'package:core_widgets/cores.dart' show ComponentProvider, Div, Scroll, Stack, Text;
import 'package:core_widgets/style.dart' show BoxShadow;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../components.dart';
import '../controls/button.dart';
import '../controls/command.dart';
import '../controls/input.dart';
import '../controls/skin.dart';
import '../controls/symbol.dart';

/// Windows 模态对话框。路由、焦点闭环及安全区由基础对话框管理。
/// [actions] 位于浅灰色底栏；正文过高时只滚动正文。
class const WinDialog({
  super.key,
  required final String title,
  required final Widget child,
  final List<Widget> actions = const [],
  final Widget? icon,
  final VoidCallback? onClose,

  /// 禁用标题栏关闭和 Esc。仅用于必须从明确命令中选择结果的对话框。
  final bool closeEnabled = true,

  /// 正文默认自动纵向滚动。含表格、文件视图等自带滚动的正文可关闭它，以获得有限的视口高度。
  final bool scrollable = true,
  final EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(22, 16, 22, 22),
}) extends StatefulWidget {
  /// 弹出可拖动的对话框，使用 [Navigator.pop] 传回结果。默认点击外部不丢失草稿。
  /// 依赖窗口 DPI 的布局可以提供 [widthBuilder] 代替固定 [width]，跨屏时保留当前输入。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    double width = 420,
    double Function(BuildContext context)? widthBuilder,
    bool dismissible = false,
  }) => base.Dialog.show<T>(
    context,
    builder: (context) => _DialogArea(
      width: widthBuilder?.call(context) ?? width,
      dismissible: dismissible,
      child: Builder(builder: builder),
    ),
    dismissible: dismissible,
    constraints: const BoxConstraints(),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 100),
    modalColor: const Color(0x14000000),
    barrierLabel: '关闭对话框',
  );

  /// 用户显式确认才返回 true，右上角关闭、Esc 和取消均返回 false。
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String accept = '确定',
    String cancel = '取消',
    bool destructive = false,
    Widget? icon,
  }) async =>
      await show<bool>(
        context,
        builder: (context) => WinDialog(
          title: title,
          actions: [
            WinButton(autofocus: !destructive, onTap: (_) => Navigator.pop(context, true), child: accept),
            WinButton(autofocus: destructive, onTap: (_) => Navigator.pop(context, false), child: cancel),
          ],
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icon ?? const WinIcon(.help, size: 30, color: Color(0xff0078d4)),
              const SizedBox(width: 16),
              Expanded(child: Text(message, style: const .new(lineHeight: 1.55))),
            ],
          ),
        ),
      ) ??
      false;

  /// 请求一行非空文本。打开时选中初值，确认后返回去除首尾空白的文字，关闭和取消返回 null。
  /// [validate] 返回错误提示时保留用户输入，焦点回到输入框，允许继续编辑。
  static Future<String?> prompt(
    BuildContext context, {
    required String title,
    required String message,
    String initialValue = '',
    String accept = '确定',
    String cancel = '取消',
    int? maxLength,
    String? Function(String text)? validate,
  }) {
    final modern = WinFluent.of(context);
    return show<String>(
      context,
      builder: (_) => WinFluent(
        enabled: modern,
        child: _Prompt(
          title: title,
          message: message,
          initialValue: initialValue,
          accept: accept,
          cancel: cancel,
          maxLength: maxLength,
          validate: validate,
        ),
      ),
    );
  }

  /// 一条信息及确认按钮。关闭后才完成返回的 Future。
  static Future<void> alert(BuildContext context, {required String title, required String message}) => show<void>(
    context,
    builder: (context) => WinDialog(
      title: title,
      actions: [WinButton(autofocus: true, onTap: (_) => Navigator.pop(context), child: '确定')],
      child: Text(message, style: const .new(lineHeight: 1.55)),
    ),
  );

  @override
  State<WinDialog> createState() => _WinDialogState();
}

class const _Prompt({
  required final String title,
  required final String message,
  required final String initialValue,
  required final String accept,
  required final String cancel,
  required final int? maxLength,
  required final String? Function(String)? validate,
}) extends StatefulWidget {
  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  final _field = GlobalKey<base.InputState>();
  final _focus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _field.currentState?.selectAll();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final input = _field.currentState;
    if (input == null || input.isComposing || ModalRoute.isCurrentOf(context) == false) return;
    final text = input.text.trim();
    final error = text.isEmpty
        ? ((ComponentProvider.of(context) as WinComponents).labels == .english ? 'Enter a value.' : '请输入有效内容。')
        : widget.validate?.call(text);
    if (error == null) {
      Navigator.pop(context, text);
      return;
    }
    setState(() => _error = error);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _error != null) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return WinDialog(
      title: widget.title,
      actions: [
        WinButton(primary: true, onTap: (_) => _submit(), child: widget.accept),
        WinButton(onTap: (_) => Navigator.pop(context), child: widget.cancel),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          Text(widget.message, style: const .new(lineHeight: 1.4)),
          WinInput(
            key: _field,
            focusNode: _focus,
            autofocus: true,
            value: widget.initialValue,
            error: _error != null,
            maxLength: widget.maxLength,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          if (_error case final error?)
            Div(
              semantics: .new(properties: .new(liveRegion: true)),
              child: Text(
                error,
                style: .new(color: skin.contrast ? skin.ink : .new(skin.dark ? 0xffff9999 : 0xffb91e12)),
              ),
            ),
        ],
      ),
    );
  }
}

/// 在路由的安全区域内真正移动布局盒。只做绘制变换会被原位置的父盒拦下命中。
class const _DialogArea({required final double width, required final bool dismissible, required final Widget child})
    extends StatefulWidget {
  @override
  State<_DialogArea> createState() => _DialogAreaState();
}

class _DialogAreaState extends State<_DialogArea> {
  Offset _offset = Offset.zero;

  void move(Size child, Offset delta) {
    final space = _Position.space(context.size!, child);
    final next = _Position.limit(_Position.limit(_offset, space) + delta, space);
    if (_offset != next) setState(() => _offset = next);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (widget.dismissible)
        Div(
          event: .new(
            onTap: (_) {
              if (ModalRoute.isCurrentOf(context) == true) Navigator.maybePop(context);
            },
          ),
        ),
      CustomSingleChildLayout(delegate: _Position(widget.width, _offset), child: widget.child),
    ],
  );
}

class _Position extends SingleChildLayoutDelegate {
  _Position(this.width, this.offset);
  final double width;
  final Offset offset;

  static Offset space(Size area, Size child) =>
      Offset(math.max(0, (area.width - child.width) / 2), math.max(0, (area.height - child.height) / 2));

  static Offset limit(Offset offset, Offset bounds) =>
      Offset(offset.dx.clamp(-bounds.dx, bounds.dx), offset.dy.clamp(-bounds.dy, bounds.dy));

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: math.min(width, constraints.maxWidth)).copyWith(maxHeight: constraints.maxHeight);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final center = space(size, childSize);
    return center + limit(offset, center);
  }

  @override
  bool shouldRelayout(_Position oldDelegate) => width != oldDelegate.width || offset != oldDelegate.offset;
}

class _WinDialogState extends State<WinDialog> {
  int? _pointer;

  void _close() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.pop(context);
    }
  }

  void _move(PointerMoveEvent e) {
    if (_pointer != e.pointer) return;
    context.findAncestorStateOfType<_DialogAreaState>()?.move(context.size!, e.localDelta);
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    // 没有默认按钮的属性页或颜色选择器也需在首帧响应 Esc。子控件仍优先处理按键。
    return FocusScope(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          if (widget.closeEnabled) _close();
          return .handled;
        }
        return .ignored;
      },
      child: Div(
        semantics: .new(
          explicitChildNodes: true,
          properties: .new(scopesRoute: true, namesRoute: true, label: widget.title),
        ),
        style: .new(
          color: skin.ink,
          fontSize: skin.fluent ? 14 : 13,
          bgColor: skin.classic ? null : skin.paper,
          border: skin.classic
              ? null
              : .all(borderColor: skin.fluent ? skin.accent : skin.edge, borderWidth: skin.fluent ? 2 : 1),
          borderRadius: .circular(skin.aero ? 5 : 0),
          boxShadow: const [BoxShadow(color: .new(0x51000000), blurRadius: 28, offset: .new(0, 9))],
        ),
        child: Div(
          style: .new(
            options: skin.lines,
            bgColor: skin.classic ? skin.paper : null,
            border: skin.classic ? .all(borderColor: skin.edge) : null,
            padding: .all(skin.fluent ? 2 : 1),
          ),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              SizedBox(
                height: skin.fluent ? math.max(56, MediaQuery.textScalerOf(context).scale(20) * 1.4 + 18) : 30,
                child: Row(
                  children: [
                    Expanded(
                      child: Div(
                        event: .new(
                          onPointerDown: (e) {
                            if (_pointer != null || e.buttons != kPrimaryButton) return;
                            _pointer = e.pointer;
                            e.lockMouseDrag();
                          },
                          onPointerMove: (e) => _move(e.pointerEvent as PointerMoveEvent),
                          onPointerCancel: (e) {
                            if (_pointer == e.pointer) _pointer = null;
                          },
                          onPointerUp: (e) {
                            if (_pointer == e.pointer) _pointer = null;
                          },
                        ),
                        child: Row(
                          children: [
                            SizedBox(width: skin.fluent ? 22 : 10),
                            if (widget.icon != null) ...[
                              SizedBox.square(dimension: 16, child: widget.icon),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                widget.title,
                                style: .new(fontSize: skin.fluent ? 20 : 12, maxLines: 1, textOverflow: .ellipsis),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    WinCommandButton(
                      width: 46,
                      height: 30,
                      onPressed: widget.closeEnabled ? _close : null,
                      tooltip: (ComponentProvider.of(context) as WinComponents).labels == .english ? 'Close' : '关闭',
                      style: const .new(
                        onHover: .new(bgColor: .new(0xffe81123), color: .new(0xffffffff)),
                        onTap: .new(bgColor: .new(0xffc50f1f), color: .new(0xffffffff)),
                      ),
                      child: Builder(
                        builder: (context) =>
                            WinIcon(.close, color: Div.of(context).textStyle.color ?? skin.ink, size: 13),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: widget.scrollable
                    ? Scroll(
                        children: [Padding(padding: widget.padding, child: widget.child)],
                      )
                    : Padding(padding: widget.padding, child: widget.child),
              ),
              if (widget.actions.isNotEmpty)
                Div(
                  style: .new(bgColor: skin.fluent ? skin.paper : .new(skin.dark ? 0xff1c1c1c : 0xfff0f0f0)),
                  child: Padding(
                    padding: skin.fluent
                        ? const .fromLTRB(22, 4, 22, 22)
                        : const .symmetric(horizontal: 12, vertical: 11),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final count = widget.actions.length;
                        final width = (box.maxWidth - (count - 1) * 8) / count;
                        final fill = skin.fluent && count > 1 && width >= 92;
                        return Wrap(
                          alignment: .end,
                          spacing: 8,
                          runSpacing: 6,
                          children: fill
                              ? [for (final item in widget.actions) SizedBox(width: width, child: item)]
                              : widget.actions,
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
