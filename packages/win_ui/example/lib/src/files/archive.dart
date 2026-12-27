part of 'store.dart';

/// 在当前会话内生成标准 ZIP。只有虚拟磁盘中已有的命名条目能成为输入，
/// 不接受外部路径或压缩包。成员树是只读快照，同时保留虚拟图片、快捷方式等展示元数据。
extension FileArchives on FileStore {
  /// 目录连同空子目录一起快照，多选父子项只压缩一次。
  Entry compress(Iterable<Entry> entries, Entry parent) {
    _requireTarget(parent);
    final roots = _sources(entries);
    final name = unique(parent, '${roots.first.stem}.zip');
    final error = validateName(parent, name);
    if (error != null) throw FileProblem(error);
    final result = Entry._(++_next, name, .archive, null, _clock());
    for (final source in roots) {
      _addMember(result, _duplicate(source));
    }
    _encodeArchive(result);
    _edit('压缩', [result], () => _attach(result, parent));
    return result;
  }

  /// 将剪贴板里的副本添加到压缩包。原件不移动，已有同名成员不覆盖。
  List<Entry> appendToArchive(Entry archive, Iterable<Entry> entries) {
    _requireEditable(archive);
    if (archive.kind != .archive) throw const FileProblem('目标不是压缩文件夹。');
    final sources = _sources(entries);
    for (final source in sources) {
      if (source == archive || archive.ancestors.contains(source) || source.ancestors.contains(archive)) {
        throw const FileProblem('无法将压缩文件夹添加到自身。');
      }
    }
    final copies = sources.map(_duplicate).toList();
    _edit('添加到压缩文件夹', [archive, ...copies], () {
      for (final item in copies) {
        _addMember(archive, item);
      }
      _encodeArchive(archive);
      archive._modified = _clock();
    });
    return copies;
  }

  /// 在新目录中提取整个压缩包。合并到已存在的目录则走普通文件传送计划，复用冲突处理。
  Entry extractArchive(Entry archive, Entry parent, String name) {
    _requireTarget(parent);
    if (archive.kind != .archive || !available(archive)) throw const FileProblem('压缩文件夹已不可用。');
    final error = validateName(parent, name);
    if (error != null) throw FileProblem(error);
    final result = Entry._(++_next, name, .folder, null, _clock());
    for (final member in archive.children) {
      _attach(_duplicate(member), result);
    }
    _edit('提取', [result], () => _attach(result, parent));
    return result;
  }

  List<Entry> _sources(Iterable<Entry> entries) {
    final roots = _roots(entries);
    if (roots.isEmpty) throw const FileProblem('请先选择要压缩的项目。');
    for (final item in roots) {
      if (!available(item) || item.kind == .location || item.kind == .drive) throw const FileProblem('无法压缩系统位置。');
    }
    return roots;
  }

  void _addMember(Entry archive, Entry copy) {
    copy._name = unique(archive, copy.name, folder: copy.folder);
    final error = validateName(archive, copy.name);
    if (error != null) throw FileProblem(error);
    _attach(copy, archive);
  }

  /// 编码时不拼接宿主路径。文本使用 UTF-8，捕获图像、嵌套压缩包直接复用原始字节；
  /// 没有二进制内容的示例项目仅写入其虚拟表示，不按示例标称大小分配空白数据。
  void _encodeArchive(Entry archive) {
    final data = zip.Archive();
    final members = <String, Entry>{};
    void visit(Entry item, String prefix) {
      final path = '$prefix${item.name}';
      final file = item.folder
          ? zip.ArchiveFile.directory('$path/')
          : zip.ArchiveFile.bytes(
              path,
              item.png ?? item.zipBytes ?? utf8.encode(item.text.isNotEmpty ? item.text : item.target ?? ''),
            );
      file.lastModTime = item.modified.millisecondsSinceEpoch ~/ 1000;
      data.add(file);
      if (item.folder) {
        for (final child in item._children) {
          visit(child, '$path/');
        }
      } else {
        members[path] = item;
      }
    }

    for (final child in archive._children) {
      visit(child, '');
    }
    final bytes = zip.ZipEncoder().encodeBytes(data).asUnmodifiableView();
    // 读取编码器实际写入的中心目录；列表不按固定比率猜算压缩大小，也不解压每个文件。
    final index = zip.ZipDecoder()..decodeBytes(bytes);
    for (final header in index.directory.fileHeaders) {
      members[header.filename]?._compressed = header.compressedSize;
    }
    archive
      .._zip = bytes
      .._bytes = bytes.length;
  }
}
