import 'package:material_ui/material_ui.dart';

import 'preview.dart';

/// 独立启动文档示例时使用与网页相同的组件。
void main() => runApp(
  MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(spacing: 28, children: [divChoice(), divLive(), eventHost(), eventPropagation(), eventRelay()]),
        ),
      ),
    ),
  ),
);
