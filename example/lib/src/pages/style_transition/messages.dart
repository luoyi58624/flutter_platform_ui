part of 'index.dart';

/// 新消息重新入场，切换已读状态则复用节点，只过渡底色。
class _Messages extends StatefulWidget {
  const _Messages();

  @override
  State<_Messages> createState() => _MessagesState();
}

class _MessagesState extends State<_Messages> {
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 16,
    children: [
      const Div(style: _Styles.heading, child: '新消息提醒'),
      const Div(
        style: _Styles.hint,
        child: '新通知没有旧样式，只有 transition 时会直接出现。加上 starting，就能从下方 20 像素处淡入。标为已读时，底色渐变，通知不会重新入场。',
      ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          Button(
            style: _Styles.primary,
            onTap: (_) => setState(() {
              _messageId++;
              _read = false;
            }),
            child: '接收新消息',
          ),
          Button(
            style: _Styles.secondary,
            onTap: (_) => setState(() => _read = !_read),
            child: _read ? '标为未读' : '标为已读',
          ),
        ],
      ),
      _preview(withStarting: false),
      _preview(withStarting: true),
    ],
  );
}
