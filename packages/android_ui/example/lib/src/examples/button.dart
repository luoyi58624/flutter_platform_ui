import 'dart:async';

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 活动报名、取消与收藏。
class ButtonExample extends StatelessWidget {
  const ButtonExample({super.key});

  @override
  Widget build(BuildContext context) => const MyCard(title: '活动报名 · 本地演示', child: _Booking());
}

class _Booking extends StatefulWidget {
  const _Booking();

  @override
  State<_Booking> createState() => _BookingState();
}

class _BookingState extends State<_Booking> {
  Timer? _pending;
  bool _joined = false;
  bool _starred = false;

  /// 模拟确认延迟，主动取消或离开页面后都不会再改名额。
  void _book(TapEventDetails _) {
    if (_pending != null) return;
    if (_joined) {
      setState(() => _joined = false);
      return;
    }
    setState(() {
      _pending = Timer(const Duration(seconds: 2), () {
        setState(() {
          _joined = true;
          _pending = null;
        });
      });
    });
  }

  @override
  void dispose() {
    _pending?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: .spaceBetween,
    crossAxisAlignment: .center,
    spacing: 20,
    runSpacing: 20,
    children: [
      Column(
        crossAxisAlignment: .start,
        spacing: 8,
        mainAxisSize: .min,
        children: [
          const Div(
            style: Style(fontSize: 20, fontWeight: .w600),
            child: '周末摄影课',
          ),
          const Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Div(style: Style(opacity: .74), child: '周六 09:30 – 11:30'),
              Div(style: Style(opacity: .74), child: '滨江公园'),
            ],
          ),
          Div(
            semantics: .new(properties: .new(liveRegion: true)),
            child: Text(
              _joined
                  ? '已报名 · 余 3 席'
                  : _pending != null
                  ? '正在确认名额…'
                  : '可报名 · 余 4 席',
            ),
          ),
        ],
      ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: .center,
        children: [
          AndroidButton(
            key: const Key('book'),
            type: _joined ? .error : .primary,
            variant: _joined ? .outline : .base,
            loading: _pending != null,
            onTap: _book,
            child: _joined ? '取消报名' : '立即报名',
          ),
          if (_pending != null)
            AndroidButton(
              key: const Key('stop-booking'),
              variant: .text,
              onTap: (_) {
                _pending?.cancel();
                setState(() => _pending = null);
              },
              child: '停止等待',
            )
          else
            AndroidButton(
              key: const Key('favorite'),
              variant: .text,
              type: .primary,
              onTap: (_) => setState(() => _starred = !_starred),
              child: Row(
                mainAxisSize: .min,
                spacing: 6,
                children: [
                  Icon(_starred ? Icons.star : Icons.star_outline),
                  Div(key: const Key('favorite-label'), child: _starred ? '已收藏' : '收藏'),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}
