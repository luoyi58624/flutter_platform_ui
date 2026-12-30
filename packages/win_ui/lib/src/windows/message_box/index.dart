import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';

import '../../components/basic/stock/index.dart';
import '../task_dialog/index.dart';

/// 标准消息框按钮。结果区分“否”和“取消”，不会把 Esc 当成用户明确拒绝。
enum WinMessageResult {
  ok('确定'),
  yes('是(Y)', .keyY),
  no('否(N)', .keyN),
  cancel('取消'),
  retry('重试(R)', .keyR),
  abort('中止(A)', .keyA),
  ignore('忽略(I)', .keyI),
  tryAgain('重试(T)', .keyT),
  proceed('继续(C)', .keyC);

  const WinMessageResult(this.label, [this.accessKey]);
  final String label;
  final LogicalKeyboardKey? accessKey;
}

/// 与系统消息框一致的按钮顺序。没有取消选项的多选消息框必须选择一项。
enum WinMessageButtons {
  ok([.ok]),
  okCancel([.ok, .cancel]),
  yesNo([.yes, .no]),
  yesNoCancel([.yes, .no, .cancel]),
  retryCancel([.retry, .cancel]),
  abortRetryIgnore([.abort, .retry, .ignore]),
  cancelTryContinue([.cancel, .tryAgain, .proceed]);

  const WinMessageButtons(this.valuesInOrder);
  final List<WinMessageResult> valuesInOrder;
}

/// 经典消息框，统一设置默认按钮、助记键与关闭规则。自定义按钮或详细信息请使用 [WinTaskDialog]。
abstract final class WinMessageBox {
  /// [defaultButton] 不在按钮集合内时回退到第一项。仅“确定”一项时关闭也返回确定。
  static Future<WinMessageResult> show(
    BuildContext context, {
    required String title,
    required String message,
    WinStockSymbol? icon,
    WinMessageButtons buttons = .ok,
    WinMessageResult? defaultButton,
    double width = 388,
  }) async {
    final options = buttons.valuesInOrder;
    final result = await WinTaskDialog<WinMessageResult>(
      title: title,
      message: message,
      icon: icon == null ? null : WinStockIcon(icon, size: 32),
      allowClose: buttons == .ok || options.contains(WinMessageResult.cancel),
      defaultValue: defaultButton,
      buttons: [for (final item in options) .new(item, item.label, accessKey: item.accessKey)],
    ).show(context, width: width);
    return result?.value ?? (buttons == .ok ? .ok : .cancel);
  }
}
