import 'package:win_example/src/desktop/preferences.dart' show Wallpaper;
import 'package:win_example/src/desktop/wallpaper.dart' show WallpaperPicture;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 以真实符号枚举为数据源。网格单元延迟构建，搜索和读屏使用源代码里的名称。
class const IconSample({super.key}) extends StatefulWidget {
  @override
  State<IconSample> createState() => _Icons();
}

class _Icons extends State<IconSample> {
  static final _all = <SelectOption<Enum>>[
    for (final value in [...WinSymbol.values, ...WinStockSymbol.values]) .new(value: value, label: value.name),
  ];
  List<SelectOption<Enum>> _filtered = _all;
  Enum? _current = WinSymbol.windows;
  double _size = 32;
  bool _stock = false;
  String _query = '';

  void _filter() {
    _filtered = _all
        .where((entry) => (entry.value is WinStockSymbol) == _stock && entry.text.toLowerCase().contains(_query))
        .toList(growable: false);
    if (!_filtered.any((e) => e.value == _current)) _current = _filtered.firstOrNull?.value;
  }

  @override
  void initState() {
    super.initState();
    _filter();
  }

  Widget _icon(Enum value) =>
      value is WinSymbol ? WinIcon(value, size: _size) : WinStockIcon(value as WinStockSymbol, size: _size);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        DemoCommands([
          WinToggleButton(
            key: const ValueKey('symbols'),
            value: !_stock,
            child: '线框图标',
            onChanged: (_) => setState(() {
              _stock = false;
              _filter();
            }),
          ),
          WinToggleButton(
            key: const ValueKey('stock'),
            value: _stock,
            child: '系统图标',
            onChanged: (_) => setState(() {
              _stock = true;
              _filter();
            }),
          ),
          SizedBox(
            width: 96,
            child: InputNumber(
              value: _size,
              min: 12,
              max: 48,
              step: 4,
              precision: 0,
              unit: 'px',
              onChanged: (v) => setState(() => _size = v?.toDouble() ?? 32),
            ),
          ),
        ]),
        Input(
          key: const ValueKey('icon-query'),
          placeholder: '按英文名称筛选',
          themeData: WinInputThemeData(clearable: true),
          onChanged: (s) => setState(() {
            _query = s.trim().toLowerCase();
            _filter();
          }),
        ),
        SizedBox(
          height: 223,
          child: WinGridView<Enum>(
            key: ValueKey((_query, _stock)),
            options: _filtered,
            selected: {?_current},
            semanticLabel: '图标',
            onChanged: (v) => setState(() => _current = v.firstOrNull),
            minItemWidth: 95 * scale,
            itemHeight: 56 + scale * 17,
            itemBuilder: (context, item) => Column(
              mainAxisAlignment: .center,
              spacing: 2,
              children: [
                _icon(item.value),
                Text(item.text, style: const .new(fontSize: 12, maxLines: 1, textOverflow: .ellipsis)),
              ],
            ),
          ),
        ),
        if (_current case final value?)
          DemoLine('${_stock ? 'WinStockSymbol' : 'WinSymbol'}.${value.name}    ·    ${_filtered.length} 个图标')
        else
          const Text('没有匹配的图标。'),
      ],
    );
  }
}

/// 缩放反馈由单独的状态标签订阅，拖动和滚轮不会重建图集或重复解码。
class const ZoomSample({super.key}) extends StatefulWidget {
  @override
  State<ZoomSample> createState() => _Zoom();
}

class _Zoom extends State<ZoomSample> {
  static const _scenes = <Wallpaper>[.aurora, .dusk, .ocean, .fjord, .dunes, .glacier, .silk, .indigo];
  final _view = GlobalKey<WinZoomViewState>();
  final _zoom = ValueNotifier(1.0);
  bool _lens = false;
  bool _cursor = false;
  Wallpaper _scene = .aurora;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _choose(Wallpaper scene) {
    _view.currentState?.reset();
    setState(() => _scene = scene);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 9,
    children: [
      DemoCommands([
        WinCommandButton(
          tooltip: '缩小',
          style: const .new(width: 33, height: 30),
          onPressed: () => _view.currentState?.zoomTo(_zoom.value / 1.5),
          child: const WinIcon(.zoomOut),
        ),
        WinCommandButton(
          tooltip: '放大',
          style: const .new(width: 33, height: 30),
          onPressed: () => _view.currentState?.zoomTo(_zoom.value * 1.5),
          child: const WinIcon(.zoomIn),
        ),
        ValueListenableBuilder(valueListenable: _zoom, builder: (_, z, _) => Text('${(z * 100).round()}%')),
        Button(onTap: (_) => _view.currentState?.reset(), child: '适应窗口'),
        Checkbox.toggle(label: '放大镜', value: _lens, onChanged: (v) => setState(() => _lens = v)),
        Checkbox.toggle(label: '指针高亮', value: _cursor, onChanged: (v) => setState(() => _cursor = v)),
      ]),
      Div(
        style: const .new(height: 233, bgColor: .new(0xff141414)),
        child: WinMagnifier(
          enabled: _lens,
          highlightPointer: _cursor,
          lensSize: const .new(164, 90),
          child: WinZoomView(
            key: _view,
            contentSize: const .new(1600, 900),
            onZoomChanged: (z) => _zoom.value = z,
            child: WallpaperPicture(_scene),
          ),
        ),
      ),
      SizedBox(
        height: 58,
        child: WinScrollStrip(
          label: '图片',
          child: Row(
            mainAxisSize: .min,
            children: [
              for (final scene in _scenes)
                SizedBox(
                  width: 94,
                  height: 58,
                  child: WinSelectionItem(
                    selected: scene == _scene,
                    semanticLabel: scene.title,
                    onSelect: () => _choose(scene),
                    onOpen: () => _view.currentState?.zoomTo(_view.currentState!.actualZoom),
                    child: Padding(
                      padding: const .all(4),
                      child: SizedBox.expand(child: WallpaperPicture(scene, fit: .cover)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      DemoLine('${_scene.title}    ·    用滚轮缩放，放大后可以拖动。'),
    ],
  );
}
