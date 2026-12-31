import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

const _blue = Color(0xff245bca);
const _muted = Style(fontSize: 14, color: Color(0xff65738b));

/// 用骑行指南演示多层样式继承、行内组件、可展开段落和跨段选区。
class RichTextPage extends StatefulWidget {
  const RichTextPage({super.key, this.copies = 1}) : assert(copies > 0);

  /// 首帧同时排版的文章数。日常只展示一篇，长文场景可增加篇数。
  final int copies;

  @override
  State<RichTextPage> createState() => _RichTextPageState();
}

class _RichTextPageState extends State<RichTextPage> {
  final _selection = SelectionController();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '富文本',
    trailing: Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        ListenableBuilder(
          listenable: _selection,
          builder: (_, _) {
            final text = _selection.text;
            return Text(text == null ? '拖动或长按选中' : '已选 ${text.characters.length} 字', style: _muted);
          },
        ),
        Button(
          style: const Style(
            fontSize: 15,
            color: _blue,
            cursor: SystemMouseCursors.click,
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            onFocusVisible: Style(bgColor: Color(0xffedf3ff)),
          ),
          onTap: (_) => _selection.selectAll(),
          child: '全选',
        ),
      ],
    ),
    // 刻意不用懒加载：首帧挂载并排版全部文章，便于观察大量富文本的开销。
    child: SelectionArea(
      controller: _selection,
      child: Scroll(
        children: [
          Padding(
            padding: const .symmetric(horizontal: 24, vertical: 32),
            child: Center(
              child: SizedBox(
                width: 640,
                child: Div(
                  style: const .new(fontSize: 17, lineHeight: 1.8),
                  child: Column(
                    crossAxisAlignment: .stretch,
                    spacing: 32,
                    children: [
                      for (var i = 1; i <= widget.copies; i++) ...[
                        if (i > 1) const Div(style: .new(height: 1, bgColor: .new(0xffdce3ef))),
                        _RideArticle(i, widget.copies),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 每篇文章独立维护清单和路线，操作时不重建其余文章。
class _RideArticle extends StatefulWidget {
  const _RideArticle(this.number, this.total);

  final int number;
  final int total;

  @override
  State<_RideArticle> createState() => _RideArticleState();
}

class _RideArticleState extends State<_RideArticle> {
  static const _green = Color(0xff08735a);
  static const _bold = Style(fontWeight: .bold);
  static const _accent = Style(color: _blue, fontWeight: .w600);
  static const _highlight = Style(fontWeight: .bold, textBackgroundColor: Color(0xffffedb4));
  static const _heading = Style(fontSize: 20, fontWeight: .bold, margin: EdgeInsets.only(top: 14));
  final _packed = <String>{};
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 10,
    children: [
      Text([
        '周末骑行',
        const Text('  /  东湖环线', style: Style(fontSize: 19, color: _blue)),
        Text('  ${widget.number}/${widget.total}', style: _muted),
      ], style: const Style(fontSize: 28, fontWeight: .bold, lineHeight: 1.4)),
      ..._notice,
      _checklist(),
      ..._registration,
      const Text('路线与补给', style: _heading),
      _route(),
      if (_expanded) ..._itinerary(),
      ..._guide,
    ],
  );

  // 地点整体加粗，内层的「北门」只改颜色，仍与前后文字共用一个段落。
  static const _notice = [
    Text([
      '绕湖一圈，不赶速度。我们会穿过清晨的水杉林，在湖心亭等第一班渡船靠岸，再沿着旧堤骑回起点。',
      Text(
        '第一次参加也可以跟轻松组出发。',
        style: Style(color: _green, fontStyle: .italic),
      ),
    ]),
    Text('集合与出发', style: _heading),
    Text([
      '本周六在',
      Text([
        Icon.svg(
          '<svg viewBox="0 0 24 24"><path fill="currentColor" fill-rule="evenodd" '
          'd="M12 23S3 14 3 10a9 9 0 1 1 18 0c0 4-9 13-9 13ZM12 6a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7Z"/></svg>',
          size: 18,
          color: _blue,
        ),
        '东湖绿道',
        Text('北门', style: Style(color: _blue)),
      ], style: _bold),
      '集合。出发时间由 ',
      Text(
        '08:00',
        style: Style(color: Color(0xff8792a6), textDecorationLine: .lineThrough),
      ),
      ' 调整为 ',
      Icon.svg(
        '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">'
        '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/></svg>',
        size: 18,
        color: Color(0xffb3680a),
      ),
      Text('08:30', style: _highlight),
      '，请提前十分钟到达。',
    ], key: ValueKey('ride-notice')),
    Text([
      '从地铁站 ',
      Text('B2 出口', style: _accent),
      ' 出来，沿湖边步道向东走约 ',
      Text('350 米', style: _bold),
      '。看到蓝色风车后右转，签到桌就在自行车架旁。租车的朋友请先取车，再到签到桌领取号码贴。',
    ]),
  ];

  /// 文字直接嵌套；用 WidgetSpan 将进度条和图标按钮对齐到文字中线。
  Widget _checklist() {
    const items = ['头盔', '水壶', '外套'];
    return Text([
      '随身装备 ',
      WidgetSpan(
        alignment: .middle,
        child: Progress(
          value: _packed.length.toDouble(),
          max: items.length.toDouble(),
          color: _green,
          trackColor: const Color(0xffdce8e5),
          style: const Style(width: 84, height: 7, borderRadius: BorderRadius.all(Radius.circular(4))),
        ),
      ),
      Text(' ${_packed.length}/${items.length}', style: _muted),
      '\n',
      for (final item in items) ...[if (item != items.first) '  ', _equipment(item)],
    ]);
  }

  /// 图标按钮独立命中，物品名称仍是段落里的可选文字。
  Text _equipment(String item) {
    final packed = _packed.contains(item);
    return Text([
      WidgetSpan(
        alignment: .middle,
        child: Button(
          semanticLabel: packed ? '取消勾选$item' : '勾选$item',
          style: Style(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(right: 4),
            iconSize: 16,
            iconColor: const Color(0xffffffff),
            bgColor: packed ? _green : const Color(0xffedf3ff),
            border: Border.all(borderColor: packed ? _green : const Color(0xffbdcde5)),
            borderRadius: const BorderRadius.all(Radius.circular(7)),
            onFocusVisible: const Style(border: Border.all(borderColor: _blue, borderWidth: 2)),
          ),
          onTap: (_) => setState(() => packed ? _packed.remove(item) : _packed.add(item)),
          child: packed ? PlatformIcons.current.check : null,
        ),
      ),
      item,
    ], style: packed ? const Style(color: _green, textDecorationLine: .lineThrough) : _bold);
  }

  static const _registration = [
    Text('名额与费用', style: _heading),
    Text([
      '本期共 24 个名额，还剩 ',
      Text(
        6,
        style: Style(fontSize: 22, fontWeight: .bold, color: _green),
      ),
      ' 个。',
      Div(
        style: Style(
          margin: EdgeInsets.only(left: 6),
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          borderRadius: BorderRadius.all(Radius.circular(6)),
          bgColor: Color(0xffdcf6ec),
          color: _green,
          fontSize: 13,
          fontWeight: .w600,
        ),
        child: '报名中',
      ),
    ]),
    // 价格的货币符号、整数和小数共用一层颜色与字重，字号分别设置。
    Text([
      '含租车的费用为 ',
      Text([
        '¥',
        Text([Text(68, style: Style(fontSize: 26)), '.00'], style: _bold),
        Text(' / 人', style: Style(fontSize: 14)),
      ], style: Style(color: _green)),
      '，其中单车租赁 42 元、午餐 18 元、沿途补给 8 元。自带单车只需支付 ',
      Text('26 元', style: _bold),
      '。',
    ]),
    Text('周五 18:00 前可以更换车型。需要儿童座椅或小号车架，请在报名时备注。', style: _muted),
  ];

  /// 只有链接接收点击，展开的新段落紧跟在链接之后。
  Widget _route() {
    final label = _expanded ? '收起路线' : '查看路线';
    void toggle(TapEventDetails _) => setState(() => _expanded = !_expanded);

    return Text([
      '全程约 ',
      const Text('18 公里', style: _accent),
      '，沿途设有两个补给点。',
      Text(
        label,
        style: const Style(
          color: _blue,
          margin: EdgeInsets.only(left: 6),
          cursor: SystemMouseCursors.click,
          textDecorationLine: .underline,
          onHover: Style(color: Color(0xff163d96)),
          onFocusVisible: Style(bgColor: Color(0xffedf3ff)),
        ),
        event: Button.wrapEvent(onTap: toggle),
        semantics: Button.wrapSemantics(label: label, onTap: toggle),
      ),
    ]);
  }

  /// 同一组站点数据分别生成行程概览和带里程的分段说明。
  List<Widget> _itinerary() {
    const stops = [
      ('08:30', '北门', 0, '检查刹车和胎压，按组别分批出发。'),
      ('09:00', '湖心亭', 5, '停留十五分钟，领取香蕉和饮用水。'),
      ('10:00', '杉林驿站', 12, '在木平台集合，补水后拍一张全员合照。'),
      ('11:00', '北门', 18, '归还租借的单车，凭号码贴领取午餐。'),
    ];
    return [
      Text(stops.map((stop) => stop.$2).join(' → '), style: _accent),
      for (final (time, place, km, note) in stops)
        Text([Text(time, style: _accent), '  ', Text(place, style: _bold), Text('  $km km', style: _muted), '\n$note']),
    ];
  }

  static const _guide = [
    Text([
      '从北门到湖心亭的前 ',
      Text('5 km', style: _bold),
      ' 是平缓的湖岸路。过了石拱桥，绿道会分成两条，请沿',
      Text(
        '蓝色骑行标线',
        style: Style(color: _blue, textDecorationLine: .underline, textDecorationStyle: .dotted),
      ),
      '靠右行驶，左侧木栈道留给行人。',
    ]),
    Text(['第二个补给点在 ', Text('12 km', style: _bold), ' 处的杉林驿站。最后一段沿旧堤返回，途中没有便利店，离开驿站前记得把水壶装满。']),
    Text('选择自己的节奏', style: _heading),
    Text([
      Text(['轻松组  ', Text('12–15 km/h', style: Style(color: _green))], style: _bold),
      '\n适合第一次骑长距离的朋友。经过观鸟台和芦苇荡时会停下来拍照，想多留一会儿可以告诉收队员。',
    ]),
    Text([
      Text(['巡航组  ', Text('16–18 km/h', style: Style(color: _blue))], style: _bold),
      '\n适合有骑行经验的朋友。组内保持单列，遇到岔路先减速。两个组会在补给点会合，途中也能换组。',
    ]),
    Text(
      [Text('领骑员提醒', style: _accent), '\n“看不见前车时，不必加速追赶。停在最近的路标旁，告诉收队员你看到的编号，我们会回来接你。”'],
      style: Style(
        fontSize: 16,
        color: Color(0xff354d78),
        bgColor: Color(0xfff0f5ff),
        padding: EdgeInsets.all(16),
        border: Border.only(borderLeft: BorderSide(borderWidth: 3, borderColor: _blue)),
      ),
    ),
    Text('出发前的准备', style: _heading),
    Text([Text('随身携带  ', style: _bold), '头盔、水壶、防晒用品和一件轻便外套。租车点提供车锁，不提供头盔，请提前准备。']),
    Text([
      Text('天气变化  ', style: _bold),
      '如果预报有雷雨，我们会在',
      Text('周五晚 20:00', style: _highlight),
      '前发出延期通知。出门前再看一眼群公告，以免白跑一趟。',
    ]),
    Text([Text('返程安排  ', style: _bold), '午餐后可以从北门原路返回地铁站。想继续逛湖边书店的朋友，沿堤向西步行约十分钟就能到。']),
    Text(
      '周六见，别忘了带上相机。',
      style: Style(color: _green, fontStyle: .italic),
    ),
  ];
}
