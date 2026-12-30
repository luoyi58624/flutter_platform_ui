part of 'index.dart';

extension on WinComponents {
  // Win32 选中文字独立于窗口标题栏的强调色。
  Style get _win10 => _palette(
    font: 14,
    primary: const .new(0xff0078d4),
    selection: const .new(bgColor: .new(0xff0078d7), color: .new(0xffffffff)),
  );
}
