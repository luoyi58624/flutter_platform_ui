import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show InputState;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';

import '../../components/basic/button/index.dart';
import '../../components/basic/command/index.dart';
import '../../components/form/input/index.dart';
import '../../components/skin/index.dart';
import '../../components/basic/stock/index.dart';
import '../dialog/index.dart';

/// Windows 文件对话框的模式。文件夹模式不显示文件类型选择器。
enum WinFileDialogMode {
  open('打开', '打开(O)'),
  save('另存为', '保存(S)'),
  folder('选择文件夹', '选择文件夹');

  const WinFileDialogMode(this.title, this.action);
  final String title, action;
}

/// 打开、另存为和选择文件夹共用的对话框。
///
/// [browser] 是应用自己的可滚动目录视图，选中条目时可直接更新 [name]。文件名编辑器
/// 与浏览区相互独立；重新选择、过滤和键盘导航不丢失草稿。此组件不直接访问文件系统。
/// [onSubmit] 负责解析文件名、校验和确认覆盖，成功后由调用方通过 Navigator.pop 返回结果。
class const WinFileDialog({
  super.key,
  required final Widget browser,
  required final ValueNotifier<String> name,
  required final FutureOr<void> Function(String name) onSubmit,
  final WinFileDialogMode mode = .open,
  final String? title,
  final Widget? icon,
  final Widget? fileType,
  final VoidCallback? onToggleNavigation,
  final VoidCallback? onCancel,
  final ValueChanged<String>? onNameChanged,
  final FocusOnKeyEventCallback? onNameKey,
  final GlobalKey<InputState>? inputKey,
  final FocusNode? focusNode,
  final bool autofocus = true,
  final double height = 486,
}) extends StatefulWidget {
  this : assert(height > 0 && height < double.infinity);

  /// 打开带结果的文件窗口。传入的构建器可以在窗口内维护局部导航、文件类型和选择状态。
  static Future<T?> show<T>(BuildContext context, {required WidgetBuilder builder, double width = 794}) =>
      WinDialog.show<T>(context, width: width, builder: builder);

  @override
  State<WinFileDialog> createState() => _FileDialogState();
}

class _FileDialogState extends State<WinFileDialog> {
  GlobalKey<InputState>? _internal;
  FocusNode? _local;
  GlobalKey<InputState> get _input => widget.inputKey ?? (_internal ??= GlobalKey<InputState>());
  FocusNode get _focus => widget.focusNode ?? (_local ??= FocusNode(debugLabel: '文件名称'));
  bool get _folder => widget.mode == .folder;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.isCurrentOf(context) != false) _selectName();
      });
    }
  }

  void _selectName() {
    _focus.requestFocus();
    final field = _input.currentState;
    if (field != null && !field.isComposing) field.selectAll();
  }

  @override
  void dispose() {
    _local?.dispose();
    super.dispose();
  }

  /// 连续 Enter、鼠标和助记键共用同一提交锁；子对话框打开后不再处理后层输入。
  Future<void> _submit() async {
    if (_submitting || _input.currentState?.isComposing == true || ModalRoute.isCurrentOf(context) == false) return;
    _submitting = true;
    try {
      await widget.onSubmit(widget.name.value);
    } finally {
      _submitting = false;
    }
  }

  Widget _footer(BoxConstraints box) {
    final skin = ControlSkin.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final compact = box.maxWidth < 530 * scale.clamp(1, 1.4);
    final type = _folder ? null : widget.fileType;
    final input = WinInput(
      key: _input,
      focusNode: _focus,
      modelValue: widget.name,
      onKeyEvent: widget.onNameKey,
      autofocus: widget.autofocus,
      onChanged: widget.onNameChanged,
      onSubmitted: (_) => _submit(),
      style: const .new(fontSize: 12),
    );
    final label = Text(
      _folder ? '文件夹(F):' : '文件名(N):',
      style: const .new(fontSize: 12, maxLines: 1, textOverflow: .ellipsis),
    );
    return Div(
      style: .new(
        options: skin.lines,
        bgColor: skin.contrast ? skin.paper : .new(skin.dark ? 0xff282828 : 0xfff0f0f0),
        color: skin.controlInk,
        border: .only(
          borderTop: .new(borderColor: skin.contrast ? skin.ink : .new(skin.dark ? 0xff434343 : 0xffd4d4d4)),
        ),
      ),
      child: Padding(
        padding: .fromLTRB(compact ? 10 : 20, 10, compact ? 10 : 16, 10),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            if (box.maxWidth < 200 * scale && box.maxHeight > 260) ...[
              label,
              const SizedBox(height: 3),
              input,
            ] else
              Row(
                children: [
                  if (!compact) const SizedBox(width: 50),
                  if (box.maxWidth >= 145 * scale) ...[label, const SizedBox(width: 6)],
                  Expanded(child: input),
                  if (!compact && type != null) ...[const SizedBox(width: 8), SizedBox(width: 210, child: type)],
                ],
              ),
            if (compact && type != null && box.maxHeight > 235) ...[const SizedBox(height: 5), type],
            const SizedBox(height: 9),
            Row(
              children: [
                if (!compact && widget.onToggleNavigation != null)
                  WinCommandButton(
                    height: 26,
                    width: 98,
                    onPressed: widget.onToggleNavigation,
                    child: const Text('导航窗格', style: .new(fontSize: 12)),
                  ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: .end,
                    children: [
                      Flexible(
                        child: WinButton(
                          key: const ValueKey('picker-submit'),
                          onTap: (_) => _submit(),
                          child: widget.mode.action,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: WinButton(key: const ValueKey('picker-cancel'), onTap: (_) => _cancel(), child: '取消'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _cancel() {
    if (widget.onCancel case final cancel?) {
      cancel();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      SingleActivator(_folder ? .keyF : .keyN, alt: true): _selectName,
      if (!_folder) SingleActivator(widget.mode == .save ? .keyS : .keyO, alt: true): _submit,
    },
    child: WinDialog(
      title: widget.title ?? widget.mode.title,
      onClose: _cancel,
      scrollable: false,
      padding: .zero,
      icon: widget.icon ?? const WinStockIcon(.folder),
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              Expanded(child: widget.browser),
              _footer(box),
            ],
          ),
        ),
      ),
    ),
  );
}
