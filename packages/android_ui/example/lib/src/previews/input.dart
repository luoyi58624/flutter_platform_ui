import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:android_ui/android_ui.dart';

/// 带前缀图标和清除操作的项目名称输入框。
class InputPreview extends StatelessWidget {
  const InputPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = Div.of(context).textColor.withValues(alpha: .66);
    return Column(
      crossAxisAlignment: .stretch,
      mainAxisSize: .min,
      spacing: 8,
      children: [
        Text('项目名称', style: .new(color: muted, fontSize: 13)),
        const Input(
          key: Key('name'),
          // 居中时将 1px 描边对齐到像素。
          style: Style(options: .new(pixelSnap: true)),
          themeData: AndroidInputThemeData(prefixIcon: Icons.folder_open, clearable: true),
          placeholder: '输入项目名称',
        ),
      ],
    );
  }
}
