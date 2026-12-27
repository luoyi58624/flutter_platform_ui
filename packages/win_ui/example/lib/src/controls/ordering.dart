import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 以业务值保存快捷目录的位置，鼠标拖动、键盘和上下移按钮共用同一条提交路径。
class const OrderingSample({super.key}) extends StatefulWidget {
  @override
  State<OrderingSample> createState() => _Ordering();
}

class _Ordering extends State<OrderingSample> {
  static const _folders = <String, WinStockSymbol>{
    '桌面': .desktop,
    '下载': .downloads,
    '文档': .documents,
    '图片': .pictures,
    '音乐': .music,
    '视频': .videos,
    '3D 对象': .objects3D,
    '项目资料': .folderFull,
    '备份': .archive,
    '收藏夹': .favorite,
    '本地磁盘 (C:)': .systemDrive,
  };
  final _order = _folders.keys.toList();
  String _current = '下载';
  bool _locked = false;

  void _move(String value, int target) => setState(() {
    _order.remove(value);
    _order.insert(target, value);
    _current = value;
  });

  @override
  Widget build(BuildContext context) {
    final index = _order.indexOf(_current);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        const Text('拖动常用文件夹调整显示顺序，或按 Alt + ↑ / ↓。'),
        SizedBox(
          height: 215,
          child: WinDragListBox<String>(
            key: const ValueKey('folders-order'),
            rowHeight: 27,
            selected: {_current},
            semanticLabel: '常用文件夹',
            options: [for (final id in _order) .new(value: id, leading: WinStockIcon(_folders[id]!))],
            onChanged: (v) => setState(() => _current = v.single),
            onReorder: _locked ? null : _move,
          ),
        ),
        DemoCommands([
          WinButton(
            key: const ValueKey('folder-up'),
            child: '上移',
            disabled: _locked || index == 0,
            onTap: (_) => _move(_current, index - 1),
          ),
          WinButton(
            key: const ValueKey('folder-down'),
            child: '下移',
            disabled: _locked || index == _order.length - 1,
            onTap: (_) => _move(_current, index + 1),
          ),
          WinCheckbox(
            key: const ValueKey('folder-lock'),
            value: _locked,
            label: '锁定顺序',
            onChanged: (v) => setState(() => _locked = v),
          ),
        ]),
        DemoLine('$_current   ·   第 ${index + 1} 项，共 ${_order.length} 项'),
      ],
    );
  }
}
