import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Scroll, Text;
import 'package:core_widgets/flutter_widgets.dart';

import '../../components/feedback/info_bar/index.dart';
import '../../components/skin/index.dart';
import '../dialog/index.dart';

/// 向导中的一步。首次进入才创建正文，返回时保留输入、选区和子组件状态。
///
/// [validate] 只在下一步或完成时执行。返回 null 放行，返回错误消息则停在当前页。
/// 应只校验草稿；用户可在等待过程中取消，实际提交请放在 [WinWizard.show] 成功后。
class const WinWizardPage(
  final String title, {
  required final WidgetBuilder builder,
  final String? description,
  final FutureOr<String?> Function()? validate,
});

/// Windows 多步向导。各页共享调用方的草稿，不必把临时修改提前写入业务数据。
///
/// 支持 Alt+B、Alt+N、Alt+F 和 Esc。普通尺寸固定底部命令，小屏或大字时整页可滚动。
abstract final class WinWizard {
  /// 仅在最后一页通过校验并点击完成时返回 true。取消、关闭和路由返回均为 false。
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required List<WinWizardPage> pages,
    Widget? icon,
    double width = 520,
    double height = 330,
  }) async {
    if (pages.isEmpty) throw ArgumentError.value(pages, 'pages', '向导至少需要一页');
    if (width <= 0 || !width.isFinite) throw ArgumentError.value(width, 'width');
    if (height <= 0 || !height.isFinite) throw ArgumentError.value(height, 'height');
    final snapshot = List<WinWizardPage>.unmodifiable(pages);
    return await WinDialog.show<bool>(context, width: width, builder: (_) => _Wizard(title, snapshot, icon, height)) ??
        false;
  }
}

class const _Wizard(final String title, final List<WinWizardPage> pages, final Widget? icon, final double height)
    extends StatefulWidget {
  @override
  State<_Wizard> createState() => _WizardState();
}

class _WizardState extends State<_Wizard> {
  // 切换紧凑布局时将同一棵编辑树移到新的滚动宿主，避免中断输入法。
  final _body = GlobalKey();
  final _visited = <Widget>[];
  int _step = 0;
  bool _waiting = false;
  String? _error;

  bool get _last => _step == widget.pages.length - 1;
  bool get _current => mounted && ModalRoute.isCurrentOf(context) == true;

  @override
  void initState() {
    super.initState();
    _visited.add(Builder(builder: widget.pages.first.builder));
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current) return;
      if (_body.currentContext case final context?) {
        Scroll.reveal(context);
      }
    });
  }

  /// 重新进入时重新读取前面步骤的草稿。未激活的页面不参与焦点遍历和动画。
  void _visit(int step) {
    setState(() {
      _step = step;
      _waiting = false;
      _error = null;
      final page = Builder(builder: widget.pages[step].builder);
      if (_visited.length == step) {
        _visited.add(page);
      } else {
        _visited[step] = page;
      }
    });
    _reveal();
  }

  void _back() {
    if (_step > 0 && !_waiting && _current) _visit(_step - 1);
  }

  /// 异步校验只允许有一个在途请求。取消后迟到的结果不能关闭下一扇窗口。
  Future<void> _next() async {
    if (_waiting || !_current) return;
    final validate = widget.pages[_step].validate;
    if (validate != null) {
      setState(() {
        _waiting = true;
        _error = null;
      });
      String? issue;
      try {
        issue = await validate();
      } finally {
        if (mounted) setState(() => _waiting = false);
      }
      if (!mounted || !_current) return;
      if (issue != null) {
        setState(() => _error = issue);
        _reveal();
        return;
      }
    }
    if (_last) {
      Navigator.pop(context, true);
    } else {
      _visit(_step + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(.keyB, alt: true, includeRepeats: false): _back,
        SingleActivator(_last ? .keyF : .keyN, alt: true, includeRepeats: false): _next,
      },
      child: WinDialog(
        title: widget.title,
        icon: widget.icon,
        scrollable: false,
        padding: .zero,
        child: SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, box) {
              final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
              final body = _content(skin);
              final footer = _actions(skin);
              if (box.maxHeight < 210 * scale || box.maxWidth < 352 * scale) {
                return Scroll(
                  children: [
                    Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: [body, footer]),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: .stretch,
                children: [
                  Expanded(child: Scroll(children: [body])),
                  footer,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _content(ControlSkin skin) {
    final page = widget.pages[_step];
    return Div(
      key: _body,
      style: .new(padding: const .fromLTRB(22, 14, 22, 20), fontSize: skin.controlFontSize, color: skin.controlInk),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          Text(
            page.title,
            style: .new(
              color: skin.contrast ? skin.ink : .new(skin.dark ? 0xff8fd2ff : 0xff003399),
              lineHeight: 1.4,
              fontSize: skin.fluent ? 20 : 16,
            ),
          ),
          if (page.description case final note?) Text(note, style: const .new(lineHeight: 1.5)),
          if (_error case final message?) WinInfoBar(message, severity: .error),
          ExcludeFocus(
            excluding: _waiting,
            child: AbsorbPointer(
              absorbing: _waiting,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  for (var i = 0; i < _visited.length; i++)
                    Offstage(
                      offstage: i != _step,
                      child: ExcludeFocus(
                        excluding: i != _step,
                        child: TickerMode(enabled: i == _step, child: _visited[i]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions(ControlSkin skin) => Div(
    style: .new(
      options: ControlSkin.nativeEdges,
      bgColor: skin.fluent || skin.contrast ? skin.paper : .new(skin.dark ? 0xff1c1c1c : 0xfff0f0f0),
      border: skin.fluent ? null : .only(borderTop: .new(borderColor: skin.contrast ? skin.ink : skin.edge)),
      padding: const .symmetric(horizontal: 12, vertical: 11),
    ),
    child: Wrap(
      alignment: .end,
      crossAxisAlignment: .center,
      spacing: 7,
      runSpacing: 6,
      children: [
        if (widget.pages.length > 1) Button(disabled: _step == 0 || _waiting, onTap: (_) => _back(), child: '上一步(B)'),
        Button(
          autofocus: true,
          type: skin.fluent ? .primary : null,
          disabled: _waiting,
          onTap: (_) => _next(),
          child: _waiting
              ? '正在验证…'
              : _last
              ? '完成(F)'
              : '下一步(N)',
        ),
        Button(
          onTap: (_) {
            if (_current) Navigator.pop(context, false);
          },
          child: '取消',
        ),
      ],
    ),
  );
}
