import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart' show VirtualFileDialog;
import 'package:win_example/src/files/store.dart' show Entry;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 演示三个模式共用资源管理器中的目录与过滤器，不接触宿主文件。
class const FileSample({super.key}) extends StatefulWidget {
  @override
  State<FileSample> createState() => _FileSample();
}

class _FileSample extends State<FileSample> {
  static const _initial = '本周计划\n\n整理项目文档，周五提交会议记录。';
  final _text = ValueNotifier(_initial);
  String _loaded = _initial;
  Entry? _folder, _file;
  Entry get _start {
    final files = DesktopSession.of(context).files;
    final folder = _folder;
    return folder != null && files.available(folder) ? folder : files.documents;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _choose(WinFileDialogMode mode) async {
    final start = _start;
    if (mode == .folder) {
      final folder = await VirtualFileDialog.folder(context, start: start);
      if (mounted && folder != null) setState(() => _folder = folder);
      return;
    }
    final opening = mode == .open;
    if (opening && _text.value != _loaded) {
      final ok = await WinDialog.confirm(
        context,
        title: '打开文档',
        message: '放弃未保存的草稿并打开其他文档？',
        accept: '放弃',
        destructive: true,
      );
      if (!mounted || !ok) return;
    }
    final next = opening
        ? await VirtualFileDialog.open(context, start: start, filter: .text)
        : await VirtualFileDialog.saveText(context, _text.value, start: start, name: _file?.name ?? '本周计划.txt');
    if (!mounted || next == null) return;
    if (next.kind != .text) {
      await WinMessageBox.show(context, title: '打开文档', message: '这个示例只编辑纯文本文档。');
      return;
    }
    setState(() {
      _file = next;
      _folder = next.parent;
      _text.value = _loaded = next.text;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    mainAxisSize: .min,
    spacing: 10,
    children: [
      DemoCommands([
        for (final item in WinFileDialogMode.values)
          Button(key: ValueKey('file-${item.name}-demo'), onTap: (_) => _choose(item), child: '${item.title}…'),
      ]),
      DemoGroup('当前文档', [
        WinPropertyRow('起始目录', _start.path, labelWidth: 76, leading: const WinStockIcon(.folder)),
        WinPropertyRow('文件名', _file?.name ?? '未保存', labelWidth: 76, leading: const WinStockIcon(.text)),
      ]),
      Input.textarea(key: const ValueKey('demo-draft'), modelValue: _text, minLine: 4, maxLine: 4),
      const Text('打开、另存为和选择文件夹只使用此桌面的虚拟磁盘。'),
    ],
  );
}
