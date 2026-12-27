part of 'store.dart';

/// 资源管理器的筛选项。菜单和手动输入使用同一组别名，替换筛选时保留其他条件及引号。
enum FileSearchField {
  kind('种类', ['kind', '类型']),
  extension('扩展名', ['ext', 'extension']),
  modified('修改日期', ['modified', 'datemodified', 'date', '日期']),
  size('大小', ['size']),
  name('名称', ['name', '文件名']),
  content('内容', ['content', 'contents']);

  const FileSearchField(this.label, this._aliases);
  final String label;
  final List<String> _aliases;

  static (FileSearchField?, String) _parse(String token) {
    final colon = token.indexOf(_colon);
    if (colon > 0) {
      final key = token.substring(0, colon).toLowerCase();
      for (final field in values) {
        if (key == field.label || field._aliases.contains(key)) return (field, token.substring(colon + 1));
      }
    }
    return (null, token);
  }

  static final _colon = RegExp('[:：]');
  static Iterable<String> _tokens(String input) sync* {
    var start = -1;
    var quoted = false;
    for (var i = 0; i < input.length; i++) {
      final c = input.codeUnitAt(i);
      if (c == 34) quoted = !quoted;
      if (!quoted && (c <= 32 || c == 0x3000)) {
        if (start >= 0) yield input.substring(start, i);
        start = -1;
      } else if (start < 0) {
        start = i;
      }
    }
    if (start >= 0) yield input.substring(start);
  }

  String? read(String input) {
    for (final token in _tokens(input)) {
      final (field, value) = _parse(token);
      if (field == this) return value.replaceAll('"', '');
    }
    return null;
  }

  String replace(String input, String? value) => [
    for (final token in _tokens(input))
      if (_parse(token).$1 != this) token,
    if (value != null) '$label:${value.contains(' ') ? '"$value"' : value}',
  ].join(' ');
}

/// 文件大小按字节比较。文件夹不因里面包含小文件而命中“大小”筛选。
enum FileSizeBand {
  empty('空', 0, '0 字节'),
  tiny('微小', 16 << 10, '0 - 16 KB'),
  small('小', 1 << 20, '16 KB - 1 MB'),
  medium('中', 128 << 20, '1 - 128 MB'),
  large('大', 1 << 30, '128 MB - 1 GB'),
  huge('巨大', 4 * 1073741824, '1 - 4 GB'),
  gigantic('极大', null, '大于 4 GB');

  const FileSizeBand(this.label, this._limit, this.range);
  final String label, range;
  final int? _limit;

  static FileSizeBand of(int bytes) => values.firstWhere((v) => v._limit == null || bytes <= v._limit);
}

/// 每次查询只解析一次条件；通配符不作为正则表达式执行，避免特殊文件名改变查询含义。
class _FileQuery {
  _FileQuery(String input, this.now, this.contents) {
    for (final token in FileSearchField._tokens(input.toLowerCase())) {
      final exclude = token.startsWith('-') && token.length > 1;
      final (field, raw) = FileSearchField._parse(exclude ? token.substring(1) : token);
      final value = raw.replaceAll('"', '');
      if (value.isEmpty) continue;
      final test = _condition(field, value);
      _checks.add(exclude ? (e) => !test(e) : test);
    }
  }

  final DateTime now;
  final bool contents;
  final _checks = <bool Function(Entry)>[];

  bool matches(Entry item) {
    for (final test in _checks) {
      if (!test(item)) return false;
    }
    return true;
  }

  bool Function(Entry) _condition(FileSearchField? field, String value) {
    switch (field) {
      case .name:
      case null:
        final test = _name(value);
        return (e) =>
            test(e.name.toLowerCase()) ||
            field == null && contents && !e.folder && e.text.toLowerCase().contains(value);
      case .content:
        return (e) => !e.folder && e.text.toLowerCase().contains(value);
      case .kind:
        return switch (value) {
          '文件夹' || 'folder' => (e) => e.kind == .folder,
          '文件' || 'file' => (e) => !e.folder,
          '图片' || 'picture' || 'image' => (e) => e.kind == .image,
          '文档' || 'document' => (e) => const <FileKind>{.word, .text, .sheet, .slide, .pdf}.contains(e.kind),
          '文本' || 'text' => (e) => e.kind == .text,
          '应用程序' || 'program' => (e) => e.kind == .app,
          '压缩文件' || 'archive' => (e) => e.kind == .archive,
          '快捷方式' || 'shortcut' => (e) => e.kind == .shortcut,
          _ => (e) => e.type.toLowerCase().contains(value),
        };
      case .extension:
        final ext = value.startsWith('.') ? value : '.$value';
        return (e) => e.extension.toLowerCase() == ext;
      case .size:
        final test = _size(value);
        return (e) => !e.folder && test(e.bytes);
      case .modified:
        final range = _dates(value);
        return (e) => range != null && !e.modified.isBefore(range.$1) && e.modified.isBefore(range.$2);
    }
  }

  static bool Function(String) _name(String pattern) {
    if (pattern == '*' || pattern == '*.*') return (_) => true;
    if (!pattern.contains('?')) {
      if (!pattern.contains('*')) return (name) => name.contains(pattern);
      if (pattern.startsWith('*') && pattern.lastIndexOf('*') == 0) {
        final suffix = pattern.substring(1);
        return (name) => name.endsWith(suffix);
      }
    }
    return (name) {
      var p = 0, i = 0, star = -1, after = 0;
      while (i < name.length) {
        if (p < pattern.length && pattern[p] == '*') {
          star = p++;
          after = i;
        } else if (p < pattern.length && (pattern[p] == '?' || pattern[p] == name[i])) {
          p++;
          i++;
        } else if (star >= 0) {
          p = star + 1;
          i = ++after;
        } else {
          return false;
        }
      }
      while (p < pattern.length && pattern[p] == '*') {
        p++;
      }
      return p == pattern.length;
    };
  }

  static final _amount = RegExp(r'^(>=|<=|>|<|=)?(\d+(?:\.\d+)?)(b|kb|mb|gb|字节)?$');
  static bool Function(int) _size(String value) {
    for (final band in FileSizeBand.values) {
      if (band.label == value || band.name == value) return (n) => FileSizeBand.of(n) == band;
    }
    final m = _amount.firstMatch(value.replaceAll(' ', ''));
    if (m == null) return (_) => false;
    final n =
        double.parse(m[2]!) *
        switch (m[3]) {
          'kb' => 1024,
          'mb' => 1048576,
          'gb' => 1073741824,
          _ => 1,
        };
    return switch (m[1]) {
      '>=' => (b) => b >= n,
      '<=' => (b) => b <= n,
      '>' => (b) => b > n,
      '<' => (b) => b < n,
      _ => (b) => b == n,
    };
  }

  /// 使用相邻的日历日作为开闭区间，不用 24 小时推断某一天的结束时刻。
  (DateTime, DateTime)? _dates(String value) {
    DateTime day(int delta) => DateTime(now.year, now.month, now.day + delta);
    DateTime month(int delta) => DateTime(now.year, now.month + delta);
    final monday = 1 - now.weekday;
    switch (value) {
      case '今天' || 'today':
        return (day(0), day(1));
      case '昨天' || 'yesterday':
        return (day(-1), day(0));
      case '本周' || 'thisweek':
        return (day(monday), day(monday + 7));
      case '上周' || 'lastweek':
        return (day(monday - 7), day(monday));
      case '本月' || 'thismonth':
        return (month(0), month(1));
      case '上月' || 'lastmonth':
        return (month(-1), month(0));
      case '今年' || 'thisyear':
        return (DateTime(now.year), DateTime(now.year + 1));
      case '去年' || 'lastyear':
        return (DateTime(now.year - 1), DateTime(now.year));
    }
    DateTime? parse(String part) {
      final split = part.split(RegExp(r'[-/]'));
      if (split.length != 3) return null;
      final pieces = split.map((s) => int.tryParse(s) ?? 0).toList();
      if (pieces[0] < 1 || pieces[0] > 9999) return null;
      if (pieces[1] < 1 || pieces[1] > 12 || pieces[2] < 1 || pieces[2] > 31) return null;
      final date = DateTime(pieces[0], pieces[1], pieces[2]);
      return date.day == pieces[2] ? date : null;
    }

    final parts = value.split('..');
    if (parts.length > 2) return null;
    final start = parse(parts.first), end = parts.length == 1 ? start : parse(parts.last);
    if (start == null || end == null || end.isBefore(start)) return null;
    return (start, DateTime(end.year, end.month, end.day + 1));
  }
}
