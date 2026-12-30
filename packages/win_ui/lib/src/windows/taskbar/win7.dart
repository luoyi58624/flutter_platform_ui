part of 'index.dart';

extension on WinTaskbar {
  core.Style _win7Taskbar(Color base, Color ink) => .new(
    bgColor: base,
    color: ink,
    iconColor: ink,
    fontSize: 12,
    gradient: core.LinearGradient(
      angle: edge.vertical ? 90 : 180,
      colors: [Color.lerp(base, const .new(0xffffffff), .26)!, base.withValues(alpha: .86), base],
    ),
  );
}
