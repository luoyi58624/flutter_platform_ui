part of 'app.dart';

/// 桌面和资源管理器都走同一个提取向导。路径只从当前会话的虚拟文件夹中解析。
abstract final class ArchiveDialog {
  static Future<void> show(BuildContext context, DesktopSession session, Entry archive) async {
    final reveal = await WinDialog.show<Entry>(
      context,
      width: 572,
      builder: (_) => _Extract(session: session, archive: archive),
    );
    if (context.mounted && reveal != null && session.files.available(reveal)) {
      session.launch(.explorer, file: reveal, newWindow: true);
    }
  }
}

class const _Extract({required final DesktopSession session, required final Entry archive}) extends StatefulWidget {
  @override
  State<_Extract> createState() => _ExtractState();
}

class _ExtractState extends State<_Extract> {
  FileStore get files => widget.session.files;
  late final origin = widget.archive.ancestors.where((e) => e.writable).firstOrNull ?? files.downloads;
  late final path = ValueNotifier('${origin.path}${origin.path.endsWith('\\') ? '' : '\\'}${widget.archive.stem}');
  bool reveal = true, busy = false;
  String? error;

  @override
  void dispose() {
    path.dispose();
    super.dispose();
  }

  Future<void> _browse() async {
    final selected = await VirtualFileDialog.folder(
      context,
      title: '选择目标',
      start: files.resolve(path.value, from: origin) ?? origin,
    );
    if (selected == null || !mounted) return;
    path.value = selected.path;
    setState(() => error = null);
  }

  /// 新目录整体提交；指向已有目录时由每个重名决定选择替换或保留。
  Future<void> _extract() async {
    if (busy) return;
    final archive = widget.archive;
    final text = path.value.trim().replaceAll('/', '\\');
    try {
      if (!files.available(archive)) throw const FileProblem('压缩文件夹不再可用。');
      if (text.isEmpty) throw const FileProblem('请输入目标文件夹。');
      final existing = files.resolve(text, from: origin);
      final Entry result;
      if (existing == null) {
        final trimmed = text.replaceFirst(RegExp(r'\\+$'), '');
        final slash = trimmed.lastIndexOf('\\');
        final parent = slash < 0 ? origin : files.resolve(trimmed.substring(0, slash + 1), from: origin);
        if (parent == null || !parent.writable) throw const FileProblem('找不到上级目录。请浏览并选择可写的文件夹。');
        result = files.extractArchive(archive, parent, trimmed.substring(slash + 1));
      } else {
        if (!existing.writable) throw const FileProblem('无法写入此位置。请选择其他文件夹。');
        setState(() => busy = true);
        final entries = await FileDelivery.run(
          context,
          widget.session,
          () => files.planTransfer(archive.children, existing, move: false),
        );
        if (!mounted) return;
        setState(() => busy = false);
        if (entries == null) return;
        result = existing;
      }
      if (mounted) Navigator.pop(context, reveal ? result : null);
    } on FileProblem catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => WinDialog(
    title: '提取压缩(zipped)文件夹',
    icon: const ShellIcon('archive', size: 16),
    actions: [
      WinButton(key: const ValueKey('extract-ok'), disabled: busy, onTap: (_) => _extract(), child: '提取(E)'),
      WinButton(onTap: (_) => Navigator.pop(context), child: '取消'),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '选择一个目标并提取文件',
          style: .new(
            fontSize: 18,
            lineHeight: 1.3,
            color: .new(ThemeModeProvider.isDark(context) ? 0xff92d4ff : 0xff003399),
          ),
        ),
        const SizedBox(height: 22),
        const Text('文件将被提取到此文件夹:'),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: WinInput(
                key: const ValueKey('extract-path'),
                modelValue: path,
                autofocus: true,
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
                onSubmitted: (_) => _extract(),
              ),
            ),
            const SizedBox(width: 8),
            WinButton(key: const ValueKey('extract-browse'), onTap: (_) => _browse(), child: '浏览(B)...'),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 7),
          Text(error!, style: .new(color: .new(ThemeModeProvider.isDark(context) ? 0xffffa4a4 : 0xffb00000))),
        ],
        const SizedBox(height: 18),
        Div(
          style: .new(alignment: AlignmentDirectional.centerStart, width: '100%'),
          child: WinCheckbox(
            key: const ValueKey('extract-reveal'),
            label: '完成时显示提取的文件(F)',
            value: reveal,
            onChanged: (v) => setState(() => reveal = v),
          ),
        ),
        const SizedBox(height: 26),
      ],
    ),
  );
}
