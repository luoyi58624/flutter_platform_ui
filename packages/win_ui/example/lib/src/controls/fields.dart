import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 三种专用输入不连接任何系统服务。密码只展示长度，不流入日志、剪贴板和状态栏。
class const FieldSample({super.key}) extends StatefulWidget {
  @override
  State<FieldSample> createState() => _Fields();
}

class _Fields extends State<FieldSample> {
  final _length = ValueNotifier(0);
  bool _reveal = true, _disabled = false;
  String _address = '192.0.2.10';
  Shortcut? _shortcut = const .new(.keyK, control: true, shift: true);

  @override
  void dispose() {
    _length.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('密码框', [
        DemoField(
          '示例密码',
          Input(
            obscureText: true,
            key: const .new('password'),
            themeData: WinInputThemeData(allowReveal: _reveal),
            disabled: _disabled,
            placeholder: '使用任意示例文字',
            onChanged: (s) => _length.value = s.characters.length,
          ),
        ),
        DemoCommands([
          Checkbox.toggle(label: '允许按住查看', value: _reveal, onChanged: (v) => setState(() => _reveal = v)),
          ValueListenableBuilder(valueListenable: _length, builder: (_, n, _) => Text('已输入 $n 个字符')),
        ]),
      ]),
      DemoGroup('快捷键', [
        DemoField(
          '组合键',
          WinHotKeyBox(
            key: const ValueKey('shortcut'),
            value: _shortcut,
            onChanged: _disabled ? null : (v) => setState(() => _shortcut = v),
          ),
        ),
        const Text('在框内按下组合键，按退格键清除。不会注册系统快捷键。'),
      ]),
      DemoGroup('IP 地址', [
        DemoField(
          'IPv4 地址',
          WinIpAddressBox(
            key: const ValueKey('ipv4'),
            value: _address,
            onChanged: _disabled ? null : (v) => setState(() => _address = v),
          ),
        ),
        Text(WinIpAddressBox.isComplete(_address) ? '地址：$_address' : '每段请输入 0 到 255 之间的数字。'),
      ]),
      DemoCommands([
        Checkbox.toggle(label: '禁用输入', value: _disabled, onChanged: (v) => setState(() => _disabled = v)),
        WinHyperlink('清空地址', onPressed: _disabled ? null : () => setState(() => _address = '')),
      ]),
    ],
  );
}

/// 照片评级与日期范围在本窗口中计算，不扫描文件系统。
class const RatingSample({super.key}) extends StatefulWidget {
  @override
  State<RatingSample> createState() => _Ratings();
}

class _Ratings extends State<RatingSample> {
  static const _files = [('极光之夜', 2017), ('沙丘', 2021), ('靛蓝', 2024), ('峡湾晨曦', 2025), ('流冰', 2026)];
  final _stars = [4.5, 3.0, 2.0, 4.0, 5.0];
  List<double> _years = const [2017, 2026];
  bool _defer = true;
  @override
  Widget build(BuildContext context) {
    final albums = _files.indexed.where((row) => row.$2.$2 >= _years.first && row.$2.$2 <= _years.last);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        DemoGroup('拍摄年份', [
          Text('${_years.first.toInt()} – ${_years.last.toInt()} 年'),
          Slider<List<double>>.range(
            disableSwap: true,
            key: const ValueKey('year-range'),
            min: 2016,
            max: 2026,
            step: 1,
            value: _years,
            commitOnEnd: _defer,
            onChanged: (v) => setState(() => _years = v),
          ),
          Checkbox.toggle(label: '松开后筛选', value: _defer, onChanged: (v) => setState(() => _defer = v)),
        ]),
        DemoGroup('照片评分', [
          if (albums.isEmpty) const Text('这一时间范围没有照片。'),
          for (final (i, (name, year)) in albums)
            DemoField(
              name,
              DemoCommands([
                WinRatingControl(
                  key: ValueKey('rating-$i'),
                  semanticLabel: name,
                  value: _stars[i],
                  allowHalf: true,
                  onChanged: (v) => setState(() => _stars[i] = v),
                ),
                Text('${_stars[i].toStringAsFixed(1)} 分    $year 年'),
              ]),
            ),
        ]),
      ],
    );
  }
}
