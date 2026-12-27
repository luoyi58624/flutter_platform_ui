import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import 'session.dart';
import 'display.dart';
import 'workspace.dart';

/// 桌面的导航器、主题和平台控件预设。会话由外层持有，可以在测试中传入独立的磁盘和时钟。
class const DesktopApp({super.key, required final DesktopSession session}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Windows 桌面 · win_ui',
    debugShowCheckedModeBanner: false,
    supportedLocales: const [.new('zh', 'CN')],
    localizationsDelegates: const [_DesktopLabelsDelegate()],
    color: const Color(0xff0078d4),
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    builder: (context, child) => SessionScope(
      session: session,
      child: Builder(
        builder: (context) {
          final prefs = DesktopSession.of(context).prefs;
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              disableAnimations: media.disableAnimations || !prefs.animations,
              highContrast: media.highContrast || prefs.highContrast,
              textScaler: prefs.textScale == 1
                  ? media.textScaler
                  : TextScaler.linear(media.textScaler.scale(13) / 13 * prefs.textScale).clamp(maxScaleFactor: 2.0),
            ),
            child: ThemeModeProvider(
              data: ThemeModeData(brightness: prefs.dark ? .dark : .light),
              child: ComponentProvider(
                components: WinComponents(
                  win7: prefs.win7 && !prefs.highContrast,
                  accent: prefs.accent,
                  accentTitleBar: prefs.accentOnWindows && !prefs.highContrast,
                  caretStyle: CaretStyle(
                    color: prefs.highContrast ? prefs.accent : prefs.caretColor,
                    width: prefs.caretWidth.toDouble(),
                    motionDuration: prefs.animations ? null : Duration.zero,
                  ),
                ),
                child: IconTheme(
                  data: IconThemeData(color: prefs.foreground, size: 16),
                  child: DefaultTextStyle(
                    style: TextStyle(
                      fontFamily: 'Segoe UI',
                      fontFamilyFallback: WinComponents.fontFallback,
                      fontSize: 13,
                      color: prefs.foreground,
                    ),
                    child: DesktopDisplay(child: child!),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
    home: const DesktopWorkspace(),
  );
}

/// 这个桌面使用中文版 Win10 菜单的助记键。只在示例中提供，不影响接入 win_ui 的其他语言应用。
class _DesktopLabels extends DefaultWidgetsLocalizations {
  const _DesktopLabels();

  @override
  String get cutButtonLabel => '剪切(T)';
  @override
  String get copyButtonLabel => '复制(C)';
  @override
  String get pasteButtonLabel => '粘贴(P)';
  @override
  String get selectAllButtonLabel => '全选(A)';
}

class _DesktopLabelsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _DesktopLabelsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'zh';
  @override
  Future<WidgetsLocalizations> load(Locale locale) => SynchronousFuture(const _DesktopLabels());
  @override
  bool shouldReload(_DesktopLabelsDelegate old) => false;
}
