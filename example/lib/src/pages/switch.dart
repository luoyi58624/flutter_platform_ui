import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 开关外观由页面绘制。异步保存期间滑块停在原位。
class SwitchPage extends StatefulWidget {
  const SwitchPage({super.key});

  @override
  State<SwitchPage> createState() => _SwitchPageState();
}

class _SwitchPageState extends State<SwitchPage> {
  final _notifications = ValueNotifier(true);

  @override
  void dispose() {
    _notifications.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '开关',
    child: Scroll(
      children: [
        Padding(
          padding: const .all(24),
          child: ListGroup(
            itemStyle: const .new(minHeight: 60),
            divider: const Divider(),
            children: [
              ListTile(
                title: '消息提醒',
                trailing: Switch(modelValue: _notifications, builder: _track),
              ),
              ListTile(
                title: '云端同步',
                subtitle: '保存成功后切换',
                trailing: Switch(builder: _track, onChanged: (_) => Future<void>.delayed(const .new(seconds: 1))),
              ),
              ListTile(
                title: '暂不可用',
                trailing: Switch(disabled: true, builder: _track),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _track(BuildContext context, bool loading) {
    final state = Div.of(context);
    return Div(
      style: Style(
        width: 46,
        height: 26,
        padding: const EdgeInsets.all(3),
        borderRadius: .circular(13),
        cursor: state.isDisabled || loading ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        opacity: state.isDisabled ? .45 : 1,
        alignment: state.isSelected ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        bgColor: state.isSelected ? const Color(0xff2861dd) : const Color(0xffa4afc2),
        outline: state.hasFocusVisible
            ? const Outline(outlineWidth: 2, outlineOffset: 2, outlineColor: Color(0xff2861dd))
            : null,
        transition: const [.all(Duration(milliseconds: 180))],
      ),
      child: Div(
        style: Style(
          width: 20,
          height: 20,
          alignment: .center,
          borderRadius: .circular(10),
          bgColor: const Color(0xffffffff),
        ),
        child: loading ? '…' : null,
      ),
    );
  }
}
