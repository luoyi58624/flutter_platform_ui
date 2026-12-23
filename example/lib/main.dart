import 'package:platform_ui/platform_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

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
        components: MyComponents(),
        child: WidgetsApp(
          color: const Color(0xffffffff),
          showPerformanceOverlay: true,
          supportedLocales: const [Locale('en'), Locale('zh'), Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')],
          localizationsDelegates: const [GlobalWidgetsLocalizations.delegate],
          builder: (context, _) => Overlay.wrap(child: const HomePage()),
        ),
      ),
    );
  }
}

class MyComponents extends ElPlatformComponents {
  // @override
  // bool get isDesktop => true;
}
