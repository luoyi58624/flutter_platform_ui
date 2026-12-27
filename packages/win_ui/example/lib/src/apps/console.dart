import '../desktop/catalog.dart';
import '../desktop/clock.dart';
import '../desktop/session.dart';
import '../files/store.dart';

/// 对示例磁盘的有限命令解释器。不会启动宿主进程、读取宿主变量、执行管道或脚本。
/// 每次提交产生一个回显块；限制总量以免长期使用时把旧文件正文无限留在内存里。
class VirtualConsole {
  VirtualConsole(this.s, {Entry? start}) : _folder = start ?? s.files.profile {
    _append('$version\n(c) Microsoft Corporation。保留所有权利。\n');
  }
  final DesktopSession s;
  FileStore get fs => s.files;
  Entry _folder;
  String title = '命令提示符';
  int color = 0x07;
  final _blocks = <String>[];
  int _length = 0;
  String get transcript => _blocks.join('\n');
  String get version => 'Microsoft Windows [版本 10.0.${s.device.version}]';

  Entry get folder {
    if (!fs.available(_folder) || !_folder.folder || _folder.kind == .location) _folder = fs.profile;
    return _folder;
  }

  String get prompt => '${folder.path}>';
  Entry get drive => [folder, ...folder.ancestors].where((e) => e.kind == .drive).firstOrNull ?? fs.system;

  static const help = {
    'cd': '[目录]  显示或切换当前目录；支持 ..、/d 和盘符。',
    'cls': '清除窗口中的文字。',
    'color': '[背景前景]  使用两位十六进制值调整颜色，例如 color 0A。',
    'copy': '源文件 目标  复制文件，不覆盖已有文件。',
    'date': '/t  显示桌面日期。',
    'del': '文件名  移至回收站，不接受通配符。',
    'dir': '[/b] [/a] [路径]  列出文件和子目录，支持 *.txt。',
    'echo': '文本  显示文字；可用 > 新建或 >> 追加文本文档。',
    'exit': '关闭当前命令提示符窗口。',
    'help': '[命令]  显示本机示例支持的命令。',
    'hostname': '显示当前示例设备名。',
    'md': '目录名  新建目录。',
    'move': '源路径 目标  移动文件或目录。',
    'rd': '目录名  将空目录移至回收站。',
    'ren': '源路径 新名称  重命名文件或目录。',
    'start': '程序或路径  打开示例应用、文件夹或文档。',
    'time': '/t  显示桌面时间。',
    'title': '文字  设置当前窗口标题。',
    'type': '文件名  显示文本文档内容。',
    'ver': '显示桌面版本。',
  };

  void _append(String block) {
    const limit = 48000;
    if (block.length > limit) block = '……\n${block.substring(block.length - limit + 4)}';
    _blocks.add(block);
    _length += block.length;
    while (_blocks.length > 160 || _length > limit) {
      _length -= _blocks.removeAt(0).length;
    }
  }

  void interrupt(String line) => _append('$prompt$line^C\n');

  /// 返回 true 只表示当前窗口请求退出。输入永远不会作为主机命令转发。
  bool submit(String line) {
    final prefix = '$prompt$line';
    final typed = line.trim();
    if (typed.toLowerCase() == 'exit') return true;
    if (typed.toLowerCase() == 'cls') {
      _blocks.clear();
      _length = 0;
      return false;
    }
    if (typed.isEmpty) {
      _append(prefix);
      return false;
    }
    try {
      final message = _evaluate(typed);
      _append(message.isEmpty ? '$prefix\n' : '$prefix\n$message\n');
    } on FileProblem catch (e) {
      _append('$prefix\n${e.message}\n');
    }
    return false;
  }

  static const _syntax = FileProblem('命令语法不正确。键入 HELP 查看示例命令。');
  static const _missing = FileProblem('系统找不到指定的路径。');

  List<String> _parts(String input) {
    if ('"'.allMatches(input).length.isOdd) throw _syntax;
    return RegExp(r'"([^"]*)"|(\S+)').allMatches(input).map((m) => m[1] ?? m[2]!).toList();
  }

  Entry? _resolve(String raw) {
    final word = raw.trim().replaceAll('/', '\\');
    if (word.isEmpty || word == '.') return folder;
    if (word == '..' && folder.kind == .drive) return folder;
    if (word.startsWith('\\')) return fs.resolve('${drive.address}$word');
    // 当前目录的同名项优先于“文档”等系统别名。
    final parts = word.split('\\');
    if (folder.children.any((e) => e.name.toLowerCase() == parts.first.toLowerCase())) {
      return fs.resolve('.\\$word', from: folder);
    }
    return fs.resolve(word, from: folder);
  }

  Entry _get(String path) {
    final item = _resolve(path);
    if (item == null || !fs.available(item)) throw _missing;
    return item;
  }

  (Entry, String) _destination(String path) {
    final slash = path.replaceAll('/', '\\').lastIndexOf('\\');
    if (slash == -1) return (folder, path);
    final parent = _get(path.substring(0, slash + 1));
    return (parent, path.substring(slash + 1));
  }

  String _evaluate(String line) {
    if (line.contains(RegExp(r'[&|<\r\n]'))) throw _syntax;
    if (RegExp(r'^[a-z]:$', caseSensitive: false).hasMatch(line)) line = 'cd $line';
    if (RegExp(r'^cd(?:\\|\.{1,2}$)', caseSensitive: false).hasMatch(line)) line = 'cd ${line.substring(2)}';
    final token = line.split(RegExp(r'\s+')).first;
    final cmd = switch (token.toLowerCase()) {
      'mkdir' => 'md',
      'chdir' => 'cd',
      'rmdir' => 'rd',
      'rename' => 'ren',
      'erase' => 'del',
      final name => name,
    };
    final rest = line.substring(token.length).trim();
    if (cmd == 'echo') return _echo(rest);
    if (line.contains('>')) throw _syntax;
    final args = _parts(rest);
    String one() {
      if (args.length != 1 || args.single.isEmpty) throw _syntax;
      return args.single;
    }

    if (rest == '/?' && help.containsKey(cmd)) return '$cmd  ${help[cmd]}';
    switch (cmd) {
      case 'help':
        if (args.isNotEmpty) return help[one().toLowerCase()] ?? '未提供此命令的帮助。';
        return [
          '仅操作示例桌面，路径包含空格时请加双引号。',
          for (final entry in help.entries) '${entry.key.toUpperCase().padRight(10)}${entry.value}',
        ].join('\n');
      case 'ver':
        return version;
      case 'title':
        title = rest.isEmpty ? '命令提示符' : rest;
        return '';
      case 'hostname':
        return s.device.name;
      case 'time':
        return ShellClock.time(s.localNow, seconds: true);
      case 'date':
        return ShellClock.longDate(s.localNow);
      case 'color':
        final next = rest.isEmpty ? 7 : int.tryParse(rest, radix: 16);
        if (next == null || next < 0 || next > 255 || (next >> 4) == (next & 15)) throw _syntax;
        color = next;
        return '';
      case 'cd':
        if (args.isEmpty) return folder.path;
        if (args.first.toLowerCase() == '/d') args.removeAt(0);
        final target = _get(one());
        if (!target.folder || target.kind == .location) throw _missing;
        _folder = target;
        return '';
      case 'dir':
        return _dir(args);
      case 'md':
        final (parent, name) = _destination(one());
        fs.create(parent, name: name);
        return '';
      case 'rd':
        final dir = _get(one());
        if (!dir.folder || dir == folder || dir.children.isNotEmpty) throw const FileProblem('目录正在使用或目录不为空。');
        fs.recycleItems([dir]);
        return '';
      case 'del':
        final item = _get(one());
        if (item.folder) throw const FileProblem('请使用 RD 删除空目录。');
        fs.recycleItems([item]);
        return '';
      case 'type':
        final item = _get(one());
        if (item.kind != .text) throw const FileProblem('只能显示文本文档。');
        return item.text.replaceAll('\r\n', '\n').trimRight();
      case 'ren':
        if (args.length != 2) throw _syntax;
        fs.rename(_get(args.first), args.last);
        return '';
      case 'copy' || 'move':
        if (args.length != 2 || args.contains('')) throw _syntax;
        final item = _get(args.first);
        if (item.folder && cmd == 'copy') throw const FileProblem('COPY 仅支持文件。');
        final target = _resolve(args.last);
        if (target != null && !target.folder) throw const FileProblem('目标文件已存在。');
        if (target == null) {
          final (parent, name) = _destination(args.last);
          fs.transfer([item], parent, move: cmd == 'move', name: name);
        } else {
          fs.transfer([item], target, move: cmd == 'move', name: item.name);
        }
        return cmd == 'copy' ? '已复制 1 个文件。' : '已移动 1 个项目。';
      case 'start':
        final word = one();
        final file = _resolve(word);
        if (file != null && fs.available(file)) {
          s.openEntry(file);
          return '';
        }
        if (!s.execute(word)) throw _missing;
        return '';
      default:
        final app = DeskApp.values
            .where((a) => a.score(cmd) == 0 || a.process.split('.').first.toLowerCase() == cmd)
            .firstOrNull;
        if (app == .notepad || app == .explorer) {
          final target = args.isEmpty ? null : _get(one());
          if (app == .notepad && target != null && target.kind != .text) throw _syntax;
          s.launch(app!, file: target, newWindow: true);
          return '';
        }
        if (args.isEmpty && (app != null || cmd == 'calc' || cmd == 'taskmgr')) {
          if (s.execute(cmd)) return '';
        }
        return "'$token' 不是内部或外部命令，也不是可运行的程序或批处理文件。";
    }
  }

  String _echo(String rest) {
    final arrow = rest.indexOf('>');
    if (arrow < 0) return rest;
    final append = rest.startsWith('>>', arrow);
    final args = _parts(rest.substring(arrow + (append ? 2 : 1)));
    if (args.length != 1 || args.single.isEmpty) throw _syntax;
    final text = '${rest.substring(0, arrow).trimRight()}\r\n';
    final file = _resolve(args.single);
    if (file != null) {
      if (file.kind != .text || !append) throw const FileProblem('只可追加到已有的文本文档。');
      fs.save(file, '${file.text}$text');
    } else {
      final (parent, name) = _destination(args.single);
      fs.create(parent, kind: .text, name: name, text: text);
    }
    return '';
  }

  String _dir(List<String> args) {
    final all = args.any((a) => a.toLowerCase() == '/a');
    final short = args.any((a) => a.toLowerCase() == '/b');
    final rest = args.where((a) => !const {'/a', '/b'}.contains(a.toLowerCase())).toList();
    if (rest.length > 1) throw _syntax;
    final path = rest.isEmpty ? '' : rest.single;
    final wildcard = path.contains('*') || path.contains('?');
    final (root, glob) = wildcard ? _destination(path) : (_get(path), '*');
    final directory = root.folder ? root : root.parent!;
    final pattern = glob == '*.*' ? '*' : glob;
    final values = [
      for (final item in root.folder ? root.children : [root])
        if ((all || !item.hidden) && _matches(pattern, item.name)) item,
    ];
    if (short) return values.map((item) => item.name).join('\n');
    final output = [' ${directory.path} 的目录', ''];
    int files = 0, dirs = 0, bytes = 0;
    for (final e in values) {
      if (e.folder) {
        dirs++;
      } else {
        files++;
        bytes += e.bytes;
      }
      final size = e.folder ? '<DIR>'.padRight(13) : e.bytes.toString().padLeft(13);
      output.add('${e.timeText}    $size ${e.name}');
    }
    output.add('${files.toString().padLeft(16)} 个文件   $bytes 字节');
    output.add('${dirs.toString().padLeft(16)} 个目录');
    return output.join('\n');
  }

  /// 单目录模式匹配，用最近的 * 回溯，不把用户输入当作正则表达式。
  static bool _matches(String pattern, String name) {
    final p = pattern.toLowerCase(), n = name.toLowerCase();
    int i = 0, j = 0, repeat = -1, mark = 0;
    while (j < n.length) {
      if (i < p.length && (p[i] == '?' || p[i] == n[j])) {
        i++;
        j++;
      } else if (i < p.length && p[i] == '*') {
        repeat = i++;
        mark = j;
      } else if (repeat >= 0) {
        i = repeat + 1;
        j = ++mark;
      } else {
        return false;
      }
    }
    while (i < p.length && p[i] == '*') {
      i++;
    }
    return i == p.length;
  }

  /// 按 Tab 只提供候选，不发出命令。只访问当前虚拟目录或用户指定的虚拟父目录。
  Iterable<String> complete(String input) sync* {
    final fragment = RegExp(r'(?:"[^"]*"?|[^\s"]*)$').firstMatch(input)![0]!;
    final prefix = input.substring(0, input.length - fragment.length);
    final word = fragment.replaceAll('"', '');
    if (prefix.isEmpty) {
      for (final cmd in help.keys.where((cmd) => cmd.startsWith(word.toLowerCase()))) {
        yield cmd;
      }
      return;
    }
    final index = word.lastIndexOf(RegExp(r'[\\/]'));
    final base = word.substring(0, index + 1);
    final parent = _resolve(base);
    if (parent == null || !fs.available(parent)) return;
    final onlyFolders = prefix.trimLeft().toLowerCase().startsWith('cd ');
    for (final e in parent.children) {
      if (e.hidden || onlyFolders && !e.folder) continue;
      if (!e.name.toLowerCase().startsWith(word.substring(index + 1).toLowerCase())) continue;
      final value = '$base${e.name}';
      yield prefix + (value.contains(' ') ? '"$value"' : value);
    }
  }
}
