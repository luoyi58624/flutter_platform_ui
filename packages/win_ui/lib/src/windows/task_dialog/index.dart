import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Scroll, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';

import '../../components/basic/command/index.dart';
import '../../components/skin/index.dart';
import '../../components/basic/symbol/index.dart';
import '../../components/form/toggle/index.dart';
import '../dialog/index.dart';

/// 任务对话框的命令。用稳定的业务值返回结果，文字可本地化。
/// [note] 和 [leading] 只在命令链接上显示；[accessKey] 只绑定当前对话框。
class const WinTaskCommand<T extends Object>(
  final T value,
  final String label, {
  final String? note,
  final Widget? leading,
  final LogicalKeyboardKey? accessKey,
  final bool disabled = false,
});

/// 仅在用户执行了一项命令时产生结果。关闭和 Esc 不会保存复选项。
typedef WinTaskResult<T extends Object> = ({T value, bool checked});

/// Windows 任务对话框。上方显示操作说明和整行命令链接，下方保留普通操作、
/// 可选的详细信息和验证复选框。用 [show] 打开，选择后一次性返回命令和复选状态。
///
/// [defaultValue] 仅指定初始焦点。不匹配、禁用或未指定时从首个可用命令开始。
/// [details] 收起时不创建子树，适合放置较长的诊断信息。
class const WinTaskDialog<T extends Object>({
  super.key,
  required final String title,
  required final String message,
  final String? instruction,
  final Widget? icon,
  final Widget? details,
  final String expandLabel = '显示详细信息',
  final String collapseLabel = '隐藏详细信息',
  final String? verification,
  final bool initiallyChecked = false,
  final List<WinTaskCommand<T>> links = const [],
  final List<WinTaskCommand<T>> buttons = const [],
  final T? defaultValue,
  final bool allowClose = true,
}) extends StatefulWidget {
  /// 窗口宽度受当前导航器的安全区域和软键盘约束。
  Future<WinTaskResult<T>?> show(BuildContext context, {double width = 512}) =>
      WinDialog.show<WinTaskResult<T>>(context, width: width, builder: (_) => this);

  @override
  State<WinTaskDialog<T>> createState() => _Task<T>();
}

class _Task<T extends Object> extends State<WinTaskDialog<T>> {
  late bool _checked = widget.initiallyChecked;
  bool _expanded = false;

  /// 路由退出期间仍可能收到连按；不能把后面一个窗口一起关闭。
  void _choose(WinTaskCommand<T> item) {
    if (!item.disabled && ModalRoute.isCurrentOf(context) == true) {
      Navigator.pop<WinTaskResult<T>>(context, (value: item.value, checked: widget.verification != null && _checked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    // 不能在默认的 const <WinTaskCommand<Never>>[] 上调用 followedBy(具体类型的按钮)。
    // 单次扫描即可同时确定初始焦点与可用助记键。
    WinTaskCommand<T>? initial;
    final keys = <ShortcutActivator, VoidCallback>{};
    for (final group in [widget.links, widget.buttons]) {
      for (final entry in group) {
        if (entry.disabled) continue;
        if (initial == null || entry.value == widget.defaultValue) initial = entry;
        if (entry.accessKey case final key?) {
          keys[SingleActivator(key, alt: true)] = () => _choose(entry);
          keys[SingleActivator(key)] = () => _choose(entry);
        }
      }
    }
    final content = _body(skin, initial);
    final footer = _footer(skin, initial);
    final dialog = WinDialog(
      title: widget.title,
      // 无取消命令的 Windows 是/否对话框，必须选择一个结果；不允许构造不能退出的空对话框。
      closeEnabled: widget.allowClose || initial == null,
      padding: .zero,
      scrollable: false,
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
          // 小屏、多按钮或放大文字时让整个客户区滚动。不能让页脚挤掉全部正文。
          if (box.maxHeight < 220 * scale || box.maxWidth < 390 * scale || widget.buttons.length > 3) {
            return Scroll(
              children: [
                Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: [content, ?footer]),
              ],
            );
          }
          return Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              Flexible(child: Scroll(children: [content])),
              ?footer,
            ],
          );
        },
      ),
    );
    return keys.isEmpty ? dialog : CallbackShortcuts(bindings: keys, child: dialog);
  }

  Widget _body(ControlSkin skin, WinTaskCommand<T>? initial) {
    final inset = skin.fluent ? 22.0 : 10.0;
    final text = Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 15,
      children: [
        if (widget.instruction case final instruction?)
          Text(
            instruction,
            style: .new(
              color: skin.contrast ? skin.ink : .new(skin.dark ? 0xff8fd2ff : 0xff003399),
              fontSize: skin.fluent ? 18 : 16,
              lineHeight: 1.44,
            ),
          ),
        Text(
          widget.message,
          style: .new(color: skin.controlInk, fontSize: skin.controlFontSize, lineHeight: 1.4),
        ),
        if (_expanded && widget.details != null) widget.details!,
      ],
    );
    return Padding(
      padding: .fromLTRB(inset, 9, inset, widget.links.isEmpty ? 14 : 10),
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          if (widget.icon case final icon?)
            Row(
              crossAxisAlignment: .start,
              spacing: 14,
              children: [
                icon,
                Expanded(child: text),
              ],
            )
          else
            text,
          if (widget.links.isNotEmpty) const SizedBox(height: 24),
          for (final command in widget.links)
            WinCommandLink(
              title: command.label,
              note: command.note,
              leading: command.leading,
              autofocus: identical(initial, command),
              onPressed: command.disabled ? null : () => _choose(command),
            ),
        ],
      ),
    );
  }

  Widget? _footer(ControlSkin skin, WinTaskCommand<T>? initial) {
    if (widget.verification == null && widget.details == null && widget.buttons.isEmpty) return null;
    final dense = MediaQuery.devicePixelRatioOf(context) >= 1.5;
    final buttons = Wrap(
      alignment: .end,
      spacing: skin.fluent ? 8 : 6,
      runSpacing: 6,
      children: [
        for (final command in widget.buttons)
          Button(
            autofocus: identical(initial, command),
            type: identical(initial, command) && skin.fluent ? .primary : null,
            disabled: command.disabled,
            onTap: (_) => _choose(command),
            style: skin.classic
                ? .new(minWidth: dense ? 64 : 68, minHeight: dense ? 23 : 25, padding: const .symmetric(horizontal: 9))
                : null,
            child: command.label,
          ),
      ],
    );
    final more = widget.details == null && widget.verification == null
        ? null
        : Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            spacing: skin.fluent ? 4 : 0,
            children: [
              if (widget.details != null)
                Div(
                  semantics: .new(expanded: _expanded),
                  child: WinCommandButton(
                    semanticLabel: _expanded ? widget.collapseLabel : widget.expandLabel,
                    onPressed: () => setState(() => _expanded = !_expanded),
                    style: const .new(padding: .zero, minHeight: 22),
                    child: Row(
                      mainAxisSize: .min,
                      spacing: 7,
                      children: [
                        Div(
                          style: .new(
                            width: 19,
                            height: 19,
                            alignment: .center,
                            borderRadius: .circular(10),
                            bgColor: skin.paper,
                            border: .all(borderColor: skin.edge),
                          ),
                          child: WinIcon(_expanded ? .up : .down, size: 12, color: skin.muted),
                        ),
                        Flexible(
                          child: Text(
                            _expanded ? widget.collapseLabel : widget.expandLabel,
                            style: .new(fontSize: skin.controlFontSize, color: skin.controlInk),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (widget.verification case final label?)
                WinCheckbox(
                  label: skin.classic
                      ? Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: Text(
                            label,
                            style: .new(color: skin.controlInk, fontSize: skin.controlFontSize),
                          ),
                        )
                      : label,
                  value: _checked,
                  style: skin.classic ? const .new(minHeight: 20, padding: EdgeInsetsDirectional.only(start: 3)) : null,
                  onChanged: (v) => setState(() => _checked = v),
                ),
            ],
          );
    return Div(
      style: .new(
        bgColor: skin.fluent || skin.contrast ? skin.paper : .new(skin.dark ? 0xff1c1c1c : 0xfff0f0f0),
        padding: skin.fluent ? const .fromLTRB(22, 4, 22, 22) : const .symmetric(horizontal: 10, vertical: 9),
        options: const .new(physicalPixels: true, isAntiAlias: false),
        border: skin.fluent
            ? null
            : .only(borderTop: .new(borderColor: skin.contrast ? skin.ink : .new(skin.dark ? 0xff444444 : 0xffdfdfdf))),
      ),
      child: more == null
          ? buttons
          : LayoutBuilder(
              builder: (context, box) {
                if (widget.buttons.isEmpty) return more;
                final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
                if (box.maxWidth < (228 + 83 * widget.buttons.length) * scale) {
                  return Column(
                    crossAxisAlignment: .stretch,
                    mainAxisSize: .min,
                    spacing: 8,
                    children: [more, buttons],
                  );
                }
                return Row(
                  crossAxisAlignment: .start,
                  spacing: 10,
                  children: [
                    Expanded(flex: 3, child: more),
                    Expanded(flex: widget.buttons.length, child: buttons),
                  ],
                );
              },
            ),
    );
  }
}
