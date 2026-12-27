import 'package:flutter/widgets.dart';
import 'package:win_example/src/projects/project_files.dart';
import 'package:win_ui/win_ui.dart';

/// 只挂载项目资料库客户区，保留原来 320 宽、高文字倍率及菜单键盘路径的验收条件。
class const ProjectExample({super.key, final bool win7 = false, final bool dark = false}) extends StatefulWidget {
  @override
  State<ProjectExample> createState() => _ProjectExampleState();
}

class _ProjectExampleState extends State<ProjectExample> {
  late bool aero = widget.win7;
  late bool dark = widget.dark;
  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const Color(0xff0078d4),
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    builder: (context, child) => ThemeModeProvider(
      data: ThemeModeData(brightness: dark ? .dark : .light),
      child: ComponentProvider(
        components: WinComponents(win7: aero),
        child: DefaultTextStyle(
          style: .new(
            fontFamily: 'Segoe UI',
            fontFamilyFallback: WinComponents.fontFallback,
            fontSize: 13,
            color: .new(dark ? 0xffeeeeee : 0xff151515),
          ),
          child: child!,
        ),
      ),
    ),
    home: ProjectFiles(
      changeVersion: (value) => setState(() => aero = value),
      changeMode: (value) => setState(() => dark = value),
    ),
  );
}
