import 'dart:async';

import 'demo_imports.dart';

/// 按钮和卡片各自响应激活，并独立展示两秒加载状态。
class MyLoadingBuilder extends StatefulWidget {
  const MyLoadingBuilder({super.key, required this.builder});

  final Widget Function(bool loading, EventHandler<TapEventDetails> start) builder;

  @override
  State<MyLoadingBuilder> createState() => _MyLoadingBuilderState();
}

class _MyLoadingBuilderState extends State<MyLoadingBuilder> {
  Timer? _timer;

  void _start(TapEventDetails event) {
    if (_timer != null) return;
    setState(() {
      _timer = Timer(const Duration(seconds: 2), () => setState(() => _timer = null));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_timer != null, _start);
}
