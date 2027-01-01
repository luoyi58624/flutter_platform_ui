import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 工具带按业务标识保存顺序。跨行重排后，字号与荧光笔菜单仍然作用于同一个预览。
class const RebarSample({super.key}) extends StatefulWidget {
  @override
  State<RebarSample> createState() => _Rebar();
}

class _Rebar extends State<RebarSample> {
  static const _pens = <String, Color>{'柠檬黄': .new(0xffffee85), '浅青色': .new(0xff9debe4), '桃粉色': .new(0xffffbdcf)};
  static const _weights = <String, FontWeight>{'常规': .w400, '细体': .w300, '粗体': .w700};
  final _order = ['字重', '字号', '标记'];
  bool _locked = false, _mark = true;
  String _pen = _pens.keys.first;
  String _weight = _weights.keys.first;
  int _size = 22;
  String _text = '周五 15:30   项目会议';

  void _move(String key, int index) => setState(() {
    _order.remove(key);
    _order.insert(index, key);
  });

  WinRebarBand<String> _band(String id) {
    final Widget child = switch (id) {
      '字重' => Padding(
        padding: const .only(right: 10),
        child: Select<String>(
          options: [for (final name in _weights.keys) .new(value: name)],
          value: _weight,
          onChanged: (v) {
            if (v != null) setState(() => _weight = v);
          },
        ),
      ),
      '字号' => WinCommandBar(
        commands: [
          .new(
            key: const ValueKey('more-size'),
            tooltip: '增大字号',
            child: const WinIcon(.add),
            onPressed: _size == 40 ? null : () => setState(() => _size += 2),
          ),
          .new(
            tooltip: '减小字号',
            child: const WinIcon(.remove),
            onPressed: _size == 12 ? null : () => setState(() => _size -= 2),
          ),
          .new(tooltip: '恢复默认字号', child: const WinIcon(.undo), onPressed: () => setState(() => _size = 22)),
        ],
      ),
      _ => WinToggleSplitButton(
        key: const ValueKey('marker'),
        value: _mark,
        onChanged: (v) => setState(() => _mark = v),
        menuLabel: '选择荧光笔颜色',
        items: [
          for (final pen in _pens.entries)
            .new(
              title: pen.key,
              selected: _pen == pen.key,
              leading: Div(style: .new(width: 14, height: 14, bgColor: pen.value)),
              onPressed: () => setState(() {
                _pen = pen.key;
                _mark = true;
              }),
            ),
        ],
        child: '荧光笔',
      ),
    };
    return .new(
      value: id,
      label: id,
      width: switch (id) {
        '字重' => 201,
        '字号' => 120,
        _ => 155,
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = ThemeModeProvider.isDark(context);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 13,
      children: [
        WinRebar<String>(bands: _order.map(_band).toList(), onReorder: _locked ? null : _move),
        Input(value: _text, maxLength: 100, onChanged: (v) => setState(() => _text = v), placeholder: '输入预览文字'),
        Div(
          style: .new(
            minHeight: 110,
            alignment: .center,
            padding: const .all(14),
            bgColor: .new(dark ? 0xff161616 : 0xffffffff),
            border: .all(borderColor: .new(dark ? 0xff646464 : 0xffc7c7c7)),
            options: WinComponents.nativeLines,
          ),
          child: Div(
            style: .new(
              bgColor: _mark ? _pens[_pen] : null,
              color: _mark ? const .new(0xff101010) : null,
              fontSize: _size.toDouble(),
              fontWeight: _weights[_weight],
              lineHeight: 1.4,
            ),
            child: _text,
          ),
        ),
        DemoCommands([
          Checkbox.toggle(
            key: const ValueKey('lock-tools'),
            label: '锁定工具栏',
            value: _locked,
            onChanged: (v) => setState(() => _locked = v),
          ),
          DemoLine('$_size px · ${_mark ? _pen : '未标记'}'),
        ]),
        const Text('拖动手柄调整工具顺序，或选中手柄后按方向键。'),
      ],
    );
  }
}
