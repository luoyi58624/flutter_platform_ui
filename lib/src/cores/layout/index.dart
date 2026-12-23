import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/widgets.dart' as flutter show DefaultTextStyle, IconTheme, IconThemeData;

import '../../components/index.dart' show ComponentProvider;
import '../../components/token.dart' show TokenExt, Tokens;
import '../../extensions/color.dart' show ColorExt;
import '../../official_widgets.dart';
import '../base/button.dart' show Button;
import '../base/card.dart' show Card;
import '../div/index.dart' show Div, EventHandler, Semantics, Style, TapEventDetails;
import '../div/style/context.dart' show StyleContextAccess;

export 'scaffold.dart' show Scaffold, ScaffoldScope, ScaffoldState;

part 'app_bar.dart';
part 'bottom_tab_bar.dart';

extension on Style {
  /// 栏高不含安全区。先解析主题和断点，避免 Div 再次用变体中的高度覆盖安全区。
  Style _withInset(BuildContext context, double inset) {
    final resolved = resolveEnvironment(context);
    final height = Style.resolveLength(resolved.height, double.infinity);
    if (height == null || inset == 0) return resolved;
    return resolved.copyWith(height: height + inset, xs: null, sm: null, md: null, lg: null, xl: null, onDark: null);
  }
}
