# Windows · 按钮与设置

## 普通按钮、命令按钮和长按连发

长按加号增加份数，点撤销图标恢复到一份，最后点「打印」。关闭成功消息后还能再次提交。示例不会连接实际打印机。

<flutter-preview name="winButtons" expanded>

<<< @/../lib/examples/win_ui/buttons.dart

</flutter-preview>

`WinButton.onTap` 用于主操作；`WinCommandButton.onPressed` 适合工具栏，省略回调即禁用。`WinRepeatButton` 在按住时持续执行，示例在剩一份时把减少操作设为不可用。

`WinIcon` 通过符号枚举选择图形。只有图标时提供 `tooltip` 或 `semanticLabel`；也可以给普通目标包一层 `WinTooltip`。提交结果由 `WinInfoBar` 就地显示，点关闭时父级清空状态。

## 设置项、折叠区和分组

把备份位置切到「云端」，勾选「保留上个版本」，再折叠、展开备份位置。两个设置互不影响。

<flutter-preview name="winOptions">

<<< @/../lib/examples/win_ui/options.dart

</flutter-preview>

`WinGroupBox` 画出分组边界，`WinExpander` 接收父级管理的 `expanded`。折叠会卸载正文，所以要把需要保留的选择放在外层。多个 `WinRadio` 各自接收布尔值，使用同一个 `mode` 比较即可互斥。`WinCheckbox` 则保存独立的布尔值。
