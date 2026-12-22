part of 'core.dart';

/// 选区附属控件开关，由同一公共宿主应用到文档和编辑器。
typedef SelectionChromeVisibility = ({bool handles, bool magnifier, bool toolbar, bool contextMenu});

/// 附属控件默认全部启用，实际显隐由交互和平台策略决定。
const SelectionChromeVisibility defaultSelectionChromeVisibility = (
  handles: true,
  magnifier: true,
  toolbar: true,
  contextMenu: true,
);

/// 白盒测试识别内置 selection handle 的稳定 key。
@visibleForTesting
Key get selectionHandleVisualKey => const ValueKey<String>('selection-handle-visual');

/// selection toolbar 外壳（含自定义 buildToolbar 产物）的稳定 key：Chrome 层
/// 挂在工具条外，白盒测试按它定位。
Key get selectionToolbarKey => const ValueKey<String>('selection-toolbar');

/// 选中动作集：菜单 / 工具条只转发宿主已经具备的剪贴板与全选能力。
class SelectionActions {
  /// 创建动作集。
  const SelectionActions({
    required this.copy,
    required this.selectAll,
    this.cut,
    this.paste,
    this.selectedText,
    this.dismiss,
    this.replace,
    this.canCopy = true,
    bool? canCut,
    bool? canPaste,
    this.canSelectAll = true,
  }) : canCut = canCut ?? cut != null,
       canPaste = canPaste ?? paste != null;

  /// 剪切当前选区；null 表示宿主不提供剪切能力。
  final VoidCallback? cut;

  /// 复制当前选区。
  final VoidCallback copy;

  /// 粘贴到当前选区；null 表示宿主不提供粘贴能力。
  final VoidCallback? paste;

  /// 读取当前选区的文本，供平台动作使用。
  final ValueGetter<String?>? selectedText;

  /// 启动平台动作前执行的内容操作；附属层的关闭由公共宿主负责。
  final VoidCallback? dismiss;

  /// 系统文本处理的写回入口，内容端须校验目标身份、版本和权限。
  final ValueChanged<String>? replace;

  /// 选中当前选区根内所有可选内容。
  final VoidCallback selectAll;

  /// 当前是否可以复制。
  final bool canCopy;

  /// 当前是否可以剪切。
  final bool canCut;

  /// 当前是否可以粘贴。
  final bool canPaste;

  /// 当前是否可以全选。
  final bool canSelectAll;
}

/// 将内容命令映射为动作类型和回调，文案由上层外观提供。
List<ContextMenuButtonItem> selectionActionItems(
  BuildContext context,
  SelectionActions actions, {
  bool includeDisabled = false,
  ValueChanged<ContextMenuButtonType>? onAction,
}) {
  ContextMenuButtonItem item(ContextMenuButtonType type, VoidCallback run, bool enabled) => ContextMenuButtonItem(
    type: type,
    onPressed: enabled
        ? () {
            run();
            onAction?.call(type);
          }
        : null,
  );
  return [
    if (actions.cut != null && (actions.canCut || includeDisabled)) item(.cut, actions.cut!, actions.canCut),
    if (actions.canCopy || includeDisabled) item(.copy, actions.copy, actions.canCopy),
    if (actions.paste != null && (actions.canPaste || includeDisabled)) item(.paste, actions.paste!, actions.canPaste),
    if (actions.canSelectAll || includeDisabled) item(.selectAll, actions.selectAll, actions.canSelectAll),
  ];
}
