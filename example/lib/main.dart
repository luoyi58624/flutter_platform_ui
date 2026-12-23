import 'package:base_ui/base_ui.dart';

import 'src/pages/home.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ElView(
      style: ElStyle(
        fontFamilyFallback: [
          // '.AppleSystemUIFont',
          // 'PingFang SC',
          // 'Segoe UI',
          // 'Noto Sans SC',
          '微软雅黑',
          'Microsoft YaHei',
        ],
      ),
      child: ElComponentProvider(
        components:  MyComponents(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TapRegionSurface(child: Overlay.wrap(child: const HomePage())),
        ),
      ),
    );
  }
}

class MyComponents extends ElComponents {
  // @override
  // bool get isDesktop => true;
}
