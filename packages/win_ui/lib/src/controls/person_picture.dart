import 'package:core_widgets/base_widgets.dart' show Badge;
import 'package:flutter/widgets.dart';

import 'skin.dart';
import 'symbol.dart';

/// 通知数字或圆点。只改变覆盖层，不更改宿主尺寸和状态。
/// [count] 为 null 时显示圆点；默认隐藏不大于 0 的计数。
class const WinBadge({
  super.key,
  final int? count,
  final int max = 99,
  final bool visible = true,
  final Color? color,
  final Offset? offset,
  final Widget? child,
}) extends StatelessWidget {
  this : assert(max > 0);
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return Badge(
      value: count,
      max: max,
      isDot: count == null,
      hidden: !visible || (count != null && count! <= 0),
      bgColor: color ?? (skin.accent.computeLuminance() < .3 ? skin.accent : const Color(0xff0067b8)),
      offset: offset,
      child: child,
    );
  }
}

/// 圆形帐户头像。优先使用调用者给定的 [image]，其次为 [initials] 或从名称提取的
/// 首字。传空字符串可强制使用剪影。没有内部跳转逻辑，可以嵌入列表、菜单或命令。
class const WinPersonPicture({
  super.key,
  final String? name,
  final String? initials,
  final Widget? image,
  final double size = 48,
  final bool group = false,
  final Color? background,
  final Color? foreground,
}) extends StatelessWidget {
  this : assert(size > 0 && size < double.infinity);

  /// 按用户看到的字符切分，避免拆开组合重音、代理对和连字表情。
  String get _letters {
    if (initials != null) return initials!.trim().characters.take(2).toString();
    if (group || name == null || name!.trim().isEmpty) return '';
    final parts = name!.trim().split(RegExp(r'\s+'));
    final first = parts.first.characters.first;
    return (parts.length > 1 ? '$first${parts.last.characters.first}' : first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final color = background ?? Color(skin.dark ? 0xff515151 : 0xffdedede);
    final ink = foreground ?? Color(color.computeLuminance() > .32 ? 0xff222222 : 0xffffffff);
    final letters = _letters;
    return Semantics(
      image: true,
      label: name,
      excludeSemantics: name != null,
      child: ClipOval(
        child: ColoredBox(
          color: color,
          child: SizedBox.square(
            dimension: size,
            child:
                image ??
                Center(
                  child: letters.isEmpty
                      ? WinIcon(group ? .people : .person, size: size * .58, color: ink)
                      : Padding(
                          padding: EdgeInsets.all(size * .12),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              letters,
                              maxLines: 1,
                              style: TextStyle(color: ink, fontSize: size * .4, height: 1),
                            ),
                          ),
                        ),
                ),
          ),
        ),
      ),
    );
  }
}
