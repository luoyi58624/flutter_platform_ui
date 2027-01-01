part of 'commands.dart';

enum _PropertyPage { general, shortcut, details, extra }

/// 所有入口共用属性页；只有“应用”和“确定”提交，切换页签、Esc 都不会触碰磁盘。
class const _FileProperties({
  required final DesktopSession session,
  required final List<Entry> items,
  final ({String title, Widget content})? extra,
}) extends StatefulWidget {
  @override
  State<_FileProperties> createState() => _FilePropertiesState();
}

class _FilePropertiesState extends State<_FileProperties> {
  FileStore get fs => widget.session.files;
  List<Entry> get items => widget.items;
  Entry? get single => items.singleOrNull;
  bool get dark => ThemeModeProvider.isDark(context);
  bool get editable => items.every((e) => !e.protected && !e.packed && !e.inTrash);
  late final name = ValueNotifier(single?.name ?? '');
  late bool? readOnly = items.map((e) => e.readOnly).toSet().singleOrNull;
  late bool? hidden = items.map((e) => e.hidden).toSet().singleOrNull;
  late var observed = _snapshot();
  late DeskApp? originalApp = single == null ? null : widget.session.prefs.defaultHandler(single!.kind);
  late DeskApp? handler = originalApp;
  String? error;

  /// 搜索结果可同时含父子项；统计时不重复计数，也不把 ZIP 成员计入磁盘分配空间。
  late final summary = _summarize();
  ({int files, int folders, int size, int allocation}) _summarize() {
    final entries = <Entry>{};
    for (final item in items) {
      entries.add(item);
      if (item.folder) entries.addAll(item.descendants);
    }
    var files = 0, folders = 0, size = 0, allocation = 0;
    for (final e in entries) {
      if (e.folder) {
        if (e != single) folders++;
      } else {
        files++;
        size += e.bytes;
        allocation += ((e.bytes + 4095) ~/ 4096) * 4096;
      }
    }
    return (files: files, folders: folders, size: size, allocation: allocation);
  }

  Map<Entry, (Entry?, String, bool, bool)> _snapshot() => {
    for (final e in items) e: (e.parent, e.name, e.readOnly, e.hidden),
  };

  bool get dirty =>
      handler != originalApp ||
      editable &&
          observed.values.any(
            (original) =>
                single != null && name.value != original.$2 ||
                readOnly != null && readOnly != original.$3 ||
                hidden != null && hidden != original.$4,
          );

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  bool _apply() {
    try {
      for (final item in items) {
        if (!fs.available(item) || observed[item] != (item.parent, item.name, item.readOnly, item.hidden)) {
          throw const FileProblem('项目已更改，请重新打开属性。');
        }
      }
      final prefs = widget.session.prefs;
      if (handler != originalApp &&
          (prefs.defaultHandler(single!.kind) != originalApp || !prefs.handlers(single!.kind).contains(handler))) {
        throw const FileProblem('默认应用已更改，请重新打开属性。');
      }
      if (editable) {
        fs.applyProperties(items, name: single == null ? null : name.value, readOnly: readOnly, hidden: hidden);
      }
      if (handler != originalApp) {
        prefs.associate(single!.kind, handler!);
        originalApp = handler;
      }
      setState(() {
        observed = _snapshot();
        error = null;
      });
      return true;
    } on FileProblem catch (e) {
      setState(() => error = e.message);
      return false;
    }
  }

  String _bytes(int size) {
    final number = size.toString().replaceAllMapped(RegExp(r'\d(?=(\d{3})+$)'), (m) => '${m[0]},');
    return size < 1024 ? '$number 字节' : '${FileStore.formatBytes(size)}  ($number 字节)';
  }

  Widget get _rule => const Padding(
    padding: EdgeInsets.symmetric(vertical: 9),
    child: Div(
      style: .new(bgColor: .new(0x55888888)),
      child: SizedBox(height: 1),
    ),
  );

  Widget _row(String label, Object value, {Color? swatch, bool heading = false}) => WinPropertyRow(
    label,
    value,
    labelWidth: swatch == null ? 86 : 80,
    heading: heading,
    leading: swatch == null ? null : Div(style: .new(bgColor: swatch)),
  );

  Widget _heading(Entry? item) => Row(
    children: [
      if (item == null) const WinStockIcon(.copy, size: 34) else ShellIcon.entry(item, size: 34),
      const SizedBox(width: 18),
      Expanded(
        child: item == null
            ? Text('${items.length} 个项目')
            : editable
            ? Input(
                key: const ValueKey('properties-name'),
                modelValue: name,
                onChanged: (_) => setState(() => error = null),
                onSubmitted: (_) {
                  if (!dirty || _apply()) Navigator.pop(context, true);
                },
              )
            : Text(item.name, style: .new(maxLines: 3, textOverflow: .ellipsis)),
      ),
    ],
  );

  Widget _drive(Entry drive) {
    final total = drive.driveBytes, free = drive.freeBytes, used = total - free;
    final media = drive == fs.card;
    final usedColor = Color(free < total * .1 ? 0xffd83b01 : 0xff0078d4);
    final freeColor = Color(dark ? 0xff646464 : 0xffcccccc);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(drive),
        _rule,
        _row('类型:', media ? '可移动磁盘' : '本地磁盘'),
        _row('文件系统:', media ? 'exFAT' : 'NTFS'),
        _rule,
        _row('已用空间:', _bytes(used), swatch: usedColor),
        _row('可用空间:', _bytes(free), swatch: freeColor),
        _rule,
        _row('容量:', _bytes(total)),
        const SizedBox(height: 9),
        Row(
          children: [
            const SizedBox(width: 8),
            Div(
              semantics: .new(mergeDescendants: true, label: '已用空间'),
              child: Progress.circle(
                max: 1,
                value: used / total,
                strokeWidth: 17,
                color: usedColor,
                trackColor: freeColor,
                style: .new(width: 92, height: 92),
              ),
            ),
            const SizedBox(width: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('驱动器 ${drive.address}'),
                  const SizedBox(height: 10),
                  Button(
                    key: const ValueKey('properties-storage'),
                    onTap: (_) {
                      Navigator.pop(context, false);
                      widget.session.launch(.settings, page: 'storage');
                    },
                    child: '存储设置',
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _chooseApp(Entry item) async {
    final selected = await WinDialog.show<DeskApp>(
      context,
      builder: (dialog) => WinDialog(
        title: '选择默认应用',
        actions: [Button(onTap: (_) => Navigator.pop(dialog), child: '取消')],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(item.kind == .image ? '选择用于打开图片的应用' : '选择用于打开文本文档的应用'),
            const SizedBox(height: 10),
            for (final app in widget.session.prefs.handlers(item.kind))
              WinCommandLink(
                key: ValueKey('use-${app.name}'),
                title: app.title,
                note: app == originalApp ? '当前默认应用' : null,
                leading: app.icon(24),
                onPressed: () => Navigator.pop(dialog, app),
              ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) setState(() => handler = selected);
  }

  Widget _general() {
    final item = single;
    if (item != null && item.kind == .drive) return _drive(item);
    final application = handler;
    final locations = items.map((e) => e.parent?.path).toSet();
    final ext = item?.extension ?? '';
    final type = items.map((e) => e.type).toSet().singleOrNull ?? '多种类型';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(item),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(error!, style: .new(color: .new(dark ? 0xffff9999 : 0xffb00000))),
          ),
        _rule,
        _row(item?.folder == false ? '文件类型:' : '类型:', ext.isEmpty ? type : '$type  ($ext)'),
        if (application != null && item != null)
          _row(
            '打开方式:',
            Row(
              children: [
                application.icon(16),
                const SizedBox(width: 6),
                Expanded(child: Text(application.title)),
                if (!item.inTrash && widget.session.prefs.handlers(item.kind).length > 1)
                  Button(
                    key: const ValueKey('properties-association'),
                    onTap: (_) => _chooseApp(item),
                    child: '更改(C)...',
                  ),
              ],
            ),
          ),
        _rule,
        if (locations.length > 1 || locations.singleOrNull != null) _row('位置:', locations.singleOrNull ?? '多个位置'),
        _row('大小:', _bytes(summary.size)),
        if (item?.packed != true)
          _row('占用空间:', _bytes(summary.allocation))
        else if (item?.compressedBytes case final bytes?)
          _row('压缩后大小:', _bytes(bytes)),
        if (item == null || item.folder) _row('包含:', '${summary.files} 个文件，${summary.folders} 个文件夹'),
        if (item?.kind == .archive) _row('压缩包内容:', '${item!.count} 个项目'),
        if (item != null) ...[
          _rule,
          _row('创建时间:', FileStore.formatTime(item.created)),
          _row('修改时间:', item.timeText),
          if (fs.accessed(item) case final time?) _row('访问时间:', FileStore.formatTime(time)),
          if (item.restoreTo != null) _row('原位置:', item.restoreTo!.path),
          if (item.deletedAt != null) _row('删除时间:', FileStore.formatTime(item.deletedAt!)),
        ],
        _rule,
        _row(
          '属性:',
          Wrap(
            spacing: 14,
            runSpacing: 7,
            children: [
              Checkbox.toggle(
                key: const ValueKey('properties-readonly'),
                value: readOnly ?? false,
                indeterminate: readOnly == null,
                label: '只读(R)',
                disabled: !editable,
                onChanged: (v) => setState(() => readOnly = v),
              ),
              Checkbox.toggle(
                key: const ValueKey('properties-hidden'),
                value: hidden ?? false,
                indeterminate: hidden == null,
                label: '隐藏(H)',
                disabled: !editable,
                onChanged: (v) => setState(() => hidden = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _shortcut(Entry item) {
    final target = item.target;
    final app = DeskApp.values.where((e) => e.name == target).firstOrNull;
    final file = app != null
        ? fs.system.descendants.where((e) => e.kind == .app && e.target == target).firstOrNull
        : fs.resolve(target ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(item),
        _rule,
        _row('目标类型:', file?.type ?? (app == null ? '未知' : '应用程序')),
        _row('目标位置:', file?.parent?.name ?? app?.title ?? '位置不可用'),
        _row('目标(T):', Input(value: file?.path ?? app?.process ?? target ?? '', readOnly: true)),
        if (file?.parent != null) _row('起始位置:', file!.parent!.path),
        _rule,
        Div(
          style: .new(alignment: AlignmentDirectional.centerStart, width: '100%'),
          child: Button(
            disabled: file == null,
            onTap: (_) {
              if (dirty && !_apply()) return;
              Navigator.pop(context, true);
              widget.session.launch(.explorer, file: file, page: 'select', newWindow: true);
            },
            child: '打开文件所在的位置',
          ),
        ),
      ],
    );
  }

  Widget _details(Entry item) {
    final separator = Color(dark ? 0xff5a5a5a : 0xffd9d9d9);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row('属性', '值', heading: true),
        Div(
          style: .new(bgColor: separator),
          child: const SizedBox(height: 1),
        ),
        const SizedBox(height: 5),
        _row('名称', item.name),
        _row('类型', item.type),
        _row('路径', item.path),
        if (item.extension.isNotEmpty) _row('扩展名', item.extension),
        if (item.kind == .drive) _row('容量', _bytes(item.driveBytes)) else _row('大小', _bytes(item.bytes)),
        _row('创建日期', FileStore.formatTime(item.created)),
        _row('修改日期', item.timeText),
        if (fs.accessed(item) case final time?) _row('访问日期', FileStore.formatTime(time)),
        if (item.target != null && item.kind == .shortcut) _row('目标', item.target!),
        _row('只读', item.readOnly ? '是' : '否'),
        _row('隐藏', item.hidden ? '是' : '否'),
        if (item.packed) _row('所属压缩包', item.parent!.archive!.name),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = single;
    return WinPropertySheet<_PropertyPage>(
      title: '${item?.name ?? "${items.length} 个项目"} 属性',
      icon: item != null ? ShellIcon.entry(item) : const WinStockIcon(.copy),
      height: item == null ? 306 : 387,
      onApply: dirty ? _apply : null,
      tabs: [
        TabItem(value: .general, label: const Text('常规'), child: _general()),
        if (item != null && item.kind == .shortcut)
          TabItem(value: .shortcut, label: const Text('快捷方式'), child: _shortcut(item)),
        if (item != null) TabItem(value: .details, label: const Text('详细信息'), child: _details(item)),
        if (widget.extra case final extra?) TabItem(value: .extra, label: Text(extra.title), child: extra.content),
      ],
    );
  }
}
