import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../example_page.dart';

part 'dialog.dart';
part 'element_dialog.dart';
part 'element_dialog_content.dart';
part 'floating_panel.dart';
part 'messages.dart';
part 'overlay.dart';

/// 对比普通弹窗、Element 弹窗、Overlay 色块和消息通知的 Style 过渡。
class StyleTransitionPage extends StatelessWidget {
  const StyleTransitionPage({super.key});

  @override
  Widget build(BuildContext context) => const ExamplePage(
    title: 'Style 过渡',
    child: Center(
      child: SizedBox(
        width: 560,
        child: Scroll.single(
          padding: .all(24),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              _FloatingExamples(),
              Div(style: .new(height: 1, bgColor: .new(0xffe2e7ef))),
              _Messages(),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 页面共用的文字与按钮样式；各示例独立声明自己的动画。
abstract final class _Styles {
  static const Style heading = .new(fontSize: 20, fontWeight: .w700);
  static const Style hint = .new(fontSize: 14, lineHeight: 1.6, color: .new(0xff53647e));
  static const Style _button = .new(
    padding: .symmetric(horizontal: 18, vertical: 12),
    borderRadius: .all(.circular(10)),
    cursor: SystemMouseCursors.click,
    fontSize: 15,
    fontWeight: .w600,
    transition: [
      .fields({.opacity, .transform}, .new(milliseconds: 150)),
    ],
    onHover: .new(opacity: .88, transform: .translateY(-2)),
    onTap: .new(opacity: .72, transform: .scale(.96)),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff2861dd), outlineWidth: 2, outlineOffset: 2)),
  );
  static final primary = _button.merge(const .new(bgColor: .new(0xff2861dd), color: .new(0xffffffff)));
  static final secondary = _button.merge(const .new(bgColor: .new(0xffedf3ff), color: .new(0xff2154bb)));
}
