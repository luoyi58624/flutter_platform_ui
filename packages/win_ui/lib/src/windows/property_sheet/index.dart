import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show ComponentProvider, Div, Scroll, Text;
import 'package:core_widgets/base_widgets.dart' show TabItem;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart';
import '../../components/basic/button/index.dart';
import '../../components/layout/scroll_frame/index.dart';
import '../../components/skin/index.dart';
import '../../components/navigation/tabs/index.dart';
import '../dialog/index.dart';

/// 属性表中对齐的字段名和值。窄窗口和放大文字时自动改为上下排版。
/// [value] 可直接传入文本、数字，或交由输入框和组合框等子控件编辑的组件。
class const WinPropertyRow(
  final String label,
  final Object value, {
  super.key,
  final Widget? leading,
  final double labelWidth = 105,
  final bool heading = false,
}) extends StatelessWidget {
  this : assert(labelWidth > 0 && labelWidth < double.infinity);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final width = labelWidth * scale.clamp(1, 1.5);
    // 属性行也可直接放在桌面或普通分组框内，不能依赖对话框设置的默认字色。
    final skin = ControlSkin.of(context);
    final style = Style(
      color: skin.controlInk,
      fontSize: skin.controlFontSize,
      fontWeight: heading ? .w600 : .w400,
      lineHeight: 1.4,
    );
    final title = Text(label, style: style);
    final content = value is Widget ? value as Widget : Text(value.toString(), style: style);
    return Padding(
      padding: const .symmetric(vertical: 3.5),
      child: LayoutBuilder(
        builder: (context, box) {
          final stacked = box.maxWidth < width + (leading == null ? 0 : 24) + 105 * scale;
          return Row(
            crossAxisAlignment: .start,
            children: [
              if (leading != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 7, top: 2),
                  child: SizedBox.square(dimension: 13, child: leading),
                ),
              if (stacked)
                Expanded(
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [title, const SizedBox(height: 3), content],
                  ),
                )
              else ...[
                SizedBox(width: width, child: title),
                Expanded(child: content),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 带页签和“确定 / 取消 / 应用”的经典 Windows 属性表。作为 [WinDialog.show] 的
/// builder 结果使用，每个 [TabItem.child] 为自然高度的正文，独立滚动并保留编辑状态。
///
/// 外层维护草稿，有未保存修改时传入 [onApply]。返回 false 代表校验未通过，
/// 对话框不会退出；“应用”成功后不关闭，“取消”仅丢弃上次应用之后的修改。
class const WinPropertySheet<T extends Object>({
  super.key,
  required final String title,
  required final List<TabItem<T>> tabs,
  final Widget? icon,
  final T? initialValue,
  final bool Function()? onApply,
  final double height = 388,
}) extends StatefulWidget {
  this : assert(height > 0);

  @override
  State<WinPropertySheet<T>> createState() => _SheetState<T>();
}

class _SheetState<T extends Object> extends State<WinPropertySheet<T>> {
  late T? selected = widget.initialValue;

  T? get _current {
    final enabled = widget.tabs.where((t) => !t.disabled);
    return enabled.any((t) => t.value == selected) ? selected : enabled.firstOrNull?.value;
  }

  void _step(int delta) {
    final values = [
      for (final page in widget.tabs)
        if (!page.disabled) page.value,
    ];
    if (values.isEmpty) return;
    final index = values.indexOf(_current!);
    setState(() => selected = values[(index + delta) % values.length]);
  }

  void _ok() {
    if ((widget.onApply?.call() ?? true) && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final english = (ComponentProvider.of(context) as WinComponents).labels == .english;
    return CallbackShortcuts(
      bindings: {
        if (widget.onApply != null) const SingleActivator(LogicalKeyboardKey.keyA, alt: true): () => widget.onApply!(),
        const SingleActivator(LogicalKeyboardKey.tab, control: true): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.tab, control: true, shift: true): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.pageDown, control: true): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.pageUp, control: true): () => _step(-1),
      },
      child: WinDialog(
        title: widget.title,
        icon: widget.icon,
        scrollable: false,
        padding: EdgeInsets.zero,
        actions: [
          WinButton(autofocus: true, onTap: (_) => _ok(), child: english ? 'OK' : '确定'),
          WinButton(onTap: (_) => Navigator.pop(context, false), child: english ? 'Cancel' : '取消'),
          WinButton(
            disabled: widget.onApply == null,
            onTap: (_) => widget.onApply?.call(),
            child: english ? 'Apply' : '应用(A)',
          ),
        ],
        child: Div(
          style: .new(bgColor: .new(skin.dark ? 0xff1c1c1c : 0xfff0f0f0)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 0),
            child: SizedBox(
              height: widget.height,
              child: LayoutBuilder(
                builder: (context, box) {
                  final extent = math.max(0.0, box.maxHeight - WinTabs.stripHeightOf(context) - 1);
                  return WinTabs<T>(
                    value: _current,
                    onChanged: (value) => setState(() => selected = value),
                    contentStyle: const Style(padding: EdgeInsets.zero),
                    tabs: [
                      for (final page in widget.tabs)
                        TabItem(
                          value: page.value,
                          label: page.label,
                          disabled: page.disabled,
                          style: page.style,
                          semanticLabel: page.semanticLabel,
                          child: SizedBox(
                            height: extent,
                            child: WinScrollFrame(
                              child: Scroll(
                                primary: false,

                                children: [
                                  Padding(
                                    padding: page.child == null ? .zero : const .all(13),
                                    child: page.child ?? const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
