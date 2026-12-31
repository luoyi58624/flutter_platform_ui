import 'package:core_widgets/base_widgets.dart' show AppBar, Button, Scaffold;
import 'package:core_widgets/cores.dart' hide Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart';

import 'example_page.dart';

/// 用同一个计数器演示 Button 的自定义样式、禁用状态和整行布局。
class ButtonPage extends StatefulWidget {
  const ButtonPage({super.key});

  @override
  State<ButtonPage> createState() => _ButtonPageState();
}

class _ButtonPageState extends State<ButtonPage> {
  int _count = 0;

  // static const _base = Style(
  //   height: 44,
  //   fontSize: 15,
  //   fontWeight: .w600,
  //   color: Color(0xff2861dd),
  //   cursor: SystemMouseCursors.click,
  //   borderRadius: BorderRadius.all(Radius.circular(10)),
  //   onFocusVisible: Style(border: Border.all(borderColor: Color(0xff183682), borderWidth: 2)),
  //   onDisabled: Style(opacity: .38, cursor: SystemMouseCursors.forbidden),
  // );
  // static final _primary = _base.merge(
  //   const Style(
  //     color: Color(0xffffffff),
  //     bgColor: Color(0xff2861dd),
  //     onHover: Style(bgColor: Color(0xff174fcd)),
  //     onTap: Style(bgColor: Color(0xff133fa4)),
  //   ),
  // );
  // static final _secondary = _base.merge(
  //   const Style(
  //     bgColor: Color(0xffedf3ff),
  //     onHover: Style(bgColor: Color(0xffdce9ff)),
  //     onTap: Style(bgColor: Color(0xffcbdcff)),
  //   ),
  // );
  //
  // Widget buildButton(){
  //   return ExamplePage(
  //     title: '按钮',
  //     child: Div(
  //       style: const Style(bgColor: Color(0xfff5f7fb), alignment: Alignment.center),
  //       child: SizedBox(
  //         width: 420,
  //         child: Scroll(
  //           children: [
  //             Padding(
  //               padding: const .all(24),
  //               child: Div(
  //                 style: const .new(
  //                   bgColor: .new(0xffffffff),
  //                   padding: .all(24),
  //                   borderRadius: .all(Radius.circular(18)),
  //                   border: .all(borderColor: .new(0xffe2e7ef)),
  //                 ),
  //                 child: Column(
  //                   spacing: 14,
  //                   children: [
  //                     const Div(
  //                       style: .new(color: .new(0xff65738b), fontSize: 14),
  //                       child: '当前计数',
  //                     ),
  //                     Div(
  //                       style: const .new(fontSize: 54, fontWeight: .w700),
  //                       child: '$_count',
  //                     ),
  //                     Row(
  //                       spacing: 12,
  //                       children: [
  //                         Expanded(
  //                           child: Button(
  //                             style: _secondary,
  //                             disabled: _count == 0,
  //                             onTap: (_) => setState(() => _count--),
  //                             child: '减一',
  //                           ),
  //                         ),
  //                         Expanded(
  //                           child: Button(style: _primary, onTap: (_) => setState(() => _count++), child: '加一'),
  //                         ),
  //                       ],
  //                     ),
  //                     Button(
  //                       block: true,
  //                       style: _base,
  //                       disabled: _count == 0,
  //                       onTap: (_) => setState(() => _count = 0),
  //                       child: '重置',
  //                     ),
  //                   ],
  //                 ),
  //               ),
  //             ),
  //           ],
  //         ),
  //       ),
  //     ),
  //   );
  // }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(child: Text('xxx')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(50.0),
          child: Column(children: [...List.generate(100, (i) => Div(child: 'Item - ${i + 1}'))]),
        ),
      ),
    );
  }
}
