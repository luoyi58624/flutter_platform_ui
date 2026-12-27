import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';

import 'examples/div.dart';
import 'examples/event.dart';
import 'examples/host.dart';

/// Div 的受控选中状态与交互样式。
@Preview(name: '选中与按压', group: 'Div', size: Size(640, 144))
Widget divChoice() => const ChoiceExample();

/// 顶层通知源和继承变量。
@Preview(name: '动态文本', group: 'Div', size: Size(640, 144))
Widget divLive() => const LiveTextExample();

/// 预览使用现有 Flutter binding；外层 Div 只提供输入路径，点击由 RenderInputBox 接收。
@Preview(name: 'RenderBox 局部坐标', group: 'EventEngin', size: Size(640, 168))
Widget eventHost() => const Div(
  event: Event(behavior: .deferToChild),
  child: HostExample(),
);

/// 比较内外层收到的点击次数。
@Preview(name: '点击传播', group: 'EventEngin', size: Size(640, 208))
Widget eventPropagation() => const PropagationExample();

/// 同一笔位移由两层按需使用。
@Preview(name: '拖动接力', group: 'EventEngin', size: Size(640, 200))
Widget eventRelay() => const RelayExample();
