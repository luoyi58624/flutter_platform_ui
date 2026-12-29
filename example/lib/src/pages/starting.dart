import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 用同一条消息对比 [Style.starting] 的首次入场和 [Style.transition] 的后续更新。
class StartingPage extends StatefulWidget {
  const StartingPage({super.key});

  @override
  State<StartingPage> createState() => _StartingPageState();
}

class _StartingPageState extends State<StartingPage> {
  static const _messages = ['小满发来一张照片', '阿宁发来一条语音', '小北分享了一份文档'];
  int _messageId = 0;
  bool _read = false;

  /// 两组使用相同的目标样式和过渡，唯一区别是新节点有没有入场起点。
  Widget _preview({required bool withStarting}) => Column(
    crossAxisAlignment: .stretch,
    spacing: 8,
    children: [
      Div(
        style: const .new(fontSize: 14, fontWeight: .w600),
        child: withStarting ? 'transition + starting' : '仅 transition',
      ),
      Div(
        // 新消息换 key，创建新的 Div；切换已读状态保留 key，不会重播入场。
        key: ValueKey(_messageId),
        style: .new(
          opacity: 1,
          transform: const .translateY(0),
          // starting 只为 transition 覆盖的属性提供入场起点。
          starting: withStarting ? const .new(opacity: 0, transform: .translateY(20)) : null,
          transition: const [
            .fields({.opacity, .transform}, .new(milliseconds: 500), Curves.easeOut),
            .field(.bgColor, .new(milliseconds: 280)),
          ],
          bgColor: _read ? const .new(0xfff1f3f7) : const .new(0xffe2edff),
          padding: const .all(18),
          borderRadius: .circular(14),
        ),
        child: Row(
          spacing: 12,
          children: [
            const Icon.svg(
              '<svg viewBox="0 0 24 24"><path d="M4 4h16v13H9l-5 4V4Z M8 9h8 M8 13h5" '
              'fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"/></svg>',
              size: 22,
              color: .new(0xff2861dd),
            ),
            Expanded(child: Div(child: _messages[_messageId % _messages.length])),
            Div(
              style: .new(fontSize: 13, color: _read ? const .new(0xff59677e) : const .new(0xff2154bb)),
              child: _read ? '已读' : '未读',
            ),
          ],
        ),
      ),
    ],
  );

  static const Style _button = .new(
    padding: .symmetric(horizontal: 18, vertical: 12),
    borderRadius: .all(.circular(10)),
    cursor: SystemMouseCursors.click,
    fontSize: 15,
    fontWeight: .w600,
    onHover: .new(opacity: .88),
    onTap: .new(opacity: .72),
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff2861dd), outlineWidth: 2, outlineOffset: 2)),
  );

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '入场动画 · Style.starting',
    child: Center(
      child: SizedBox(
        width: 520,
        child: Scroll.single(
          padding: const .all(24),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 20,
            children: [
              const Div(
                style: .new(fontSize: 22, fontWeight: .w700),
                child: '新消息提醒',
              ),
              const Div(
                style: .new(fontSize: 14, lineHeight: 1.6, color: .new(0xff53647e)),
                child: '新通知没有旧样式，只有 transition 时会直接出现。加上 starting，就能从下方 20 像素处淡入。标为已读时，底色渐变，通知不会重新入场。',
              ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  Button(
                    style: _button.merge(const .new(bgColor: .new(0xff2861dd), color: .new(0xffffffff))),
                    onTap: (_) => setState(() {
                      _messageId++;
                      _read = false;
                    }),
                    child: '接收新消息',
                  ),
                  Button(
                    style: _button.merge(const .new(bgColor: .new(0xffedf3ff), color: .new(0xff2154bb))),
                    onTap: (_) => setState(() => _read = !_read),
                    child: _read ? '标为未读' : '标为已读',
                  ),
                ],
              ),
              _preview(withStarting: false),
              _preview(withStarting: true),
            ],
          ),
        ),
      ),
    ),
  );
}
