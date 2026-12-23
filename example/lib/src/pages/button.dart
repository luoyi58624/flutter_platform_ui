import 'package:base_ui/base_ui.dart';

import 'example_page.dart';

/// 用同一个计数器演示 Button 的自定义样式、禁用状态和整行布局。
class ButtonPage extends StatefulWidget {
  const ButtonPage({super.key});

  @override
  State<ButtonPage> createState() => _ButtonPageState();
}

class _ButtonPageState extends State<ButtonPage> {
  int _count = 0;

  static const _base = ElStyle(
    height: 44,
    fontSize: 15,
    fontWeight: .w600,
    color: Color(0xff2861dd),
    cursor: SystemMouseCursors.click,
    borderRadius: BorderRadius.all(Radius.circular(10)),
    onFocusVisible: ElStyle(border: ElBorder.all(borderColor: Color(0xff183682), borderWidth: 2)),
    onDisabled: ElStyle(opacity: .38, cursor: SystemMouseCursors.forbidden),
  );
  static final _primary = _base.merge(
    const ElStyle(
      color: Color(0xffffffff),
      bgColor: Color(0xff2861dd),
      onHover: ElStyle(bgColor: Color(0xff174fcd)),
      onTap: ElStyle(bgColor: Color(0xff133fa4)),
    ),
  );
  static final _secondary = _base.merge(
    const ElStyle(
      bgColor: Color(0xffedf3ff),
      onHover: ElStyle(bgColor: Color(0xffdce9ff)),
      onTap: ElStyle(bgColor: Color(0xffcbdcff)),
    ),
  );

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '按钮',
    child: ElView(
      style: const ElStyle(bgColor: Color(0xfff5f7fb), alignment: Alignment.center),
      child: SizedBox(
        width: 420,
        child: ElScroll.single(
          padding: const EdgeInsets.all(24),
          child: ElView(
            style: const ElStyle(
              bgColor: Color(0xffffffff),
              padding: EdgeInsets.all(24),
              borderRadius: BorderRadius.all(Radius.circular(18)),
              border: ElBorder.all(borderColor: Color(0xffe2e7ef)),
            ),
            child: Column(
              spacing: 14,
              children: [
                const ElView(
                  style: ElStyle(color: Color(0xff65738b), fontSize: 14),
                  child: '当前计数',
                ),
                ElView(
                  style: const ElStyle(fontSize: 54, fontWeight: .w700),
                  child: '$_count',
                ),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Button(
                        style: _secondary,
                        disabled: _count == 0,
                        onTap: (_) => setState(() => _count--),
                        child: '减一',
                      ),
                    ),
                    Expanded(
                      child: Button(style: _primary, onTap: (_) => setState(() => _count++), child: '加一'),
                    ),
                  ],
                ),
                Button(
                  block: true,
                  style: _base,
                  disabled: _count == 0,
                  onTap: (_) => setState(() => _count = 0),
                  child: '重置',
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
