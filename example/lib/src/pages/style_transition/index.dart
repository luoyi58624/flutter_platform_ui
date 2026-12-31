import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../example_page.dart';

part 'dialog.dart';
part 'element_dialog.dart';
part 'element_dialog_content.dart';
part 'messages.dart';
part 'styles.dart';

/// 对比普通弹窗、Element 弹窗、Overlay 色块和消息通知的 Style 过渡。
class StyleTransitionPage extends StatefulWidget {
  const StyleTransitionPage({super.key});

  @override
  State<StyleTransitionPage> createState() => _StyleTransitionPageState();
}

class _StyleTransitionPageState extends State<StyleTransitionPage> {
  OverlayEntry? _block;

  @override
  void dispose() {
    _removeBlock();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: 'Style 过渡',
    child: Center(
      child: SizedBox(
        width: 560,
        child: Scroll(
          children: [
            Padding(
              padding: const .all(24),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 16,
                children: [
                  const Div(style: _Styles.heading, child: '弹窗与浮层'),
                  const Div(style: _Styles.hint, child: '普通弹窗原地淡出，Element 弹窗向上淡出。色块直接插入 Overlay，点击色块即可移除。'),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Button(
                        style: _Styles.primary,
                        disabled: _block != null,
                        onTap: (_) => _showDialog(),
                        child: '打开弹窗',
                      ),
                      Button(
                        style: _Styles.primary,
                        disabled: _block != null,
                        onTap: (_) => _showElementDialog(),
                        child: 'Element 弹窗',
                      ),
                      Button(
                        style: _Styles.secondary,
                        disabled: _block != null,
                        onTap: (_) => _insertBlock(),
                        child: '插入色块',
                      ),
                    ],
                  ),
                  const Div(style: .new(height: 1, bgColor: .new(0xffe2e7ef))),
                  const _Messages(),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// 直接插入 Flutter Overlay，不加遮罩。再次点击插入按钮不会叠放多个色块。
  void _insertBlock() {
    if (_block != null) return;
    Style? leave;
    final entry = OverlayEntry(
      builder: (_) => SafeArea(
        minimum: const .all(20),
        child: Center(
          child: Transition(
            key: const .new('floating-panel'),
            show: leave == null,
            enter: _Styles.slideIn,
            leave: leave,
            onAfterLeave: () {
              if (mounted) setState(_removeBlock);
            },
            child: Builder(
              builder: (context) => Button(
                style: _Styles.block,
                onTap: (_) {
                  leave ??= _Styles.fadeOut(context);
                  _block?.markNeedsBuild();
                },
                child: '点击移除',
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    setState(() => _block = entry);
  }

  /// 正常淡出和页面直接销毁共用清理逻辑。
  void _removeBlock() {
    _block
      ?..remove()
      ..dispose();
    _block = null;
  }
}
