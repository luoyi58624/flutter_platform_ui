import 'package:flutter/widgets.dart' show BuildContext;

import '../../../cores/scroll/refresh/refresher.dart' show ElRefresher;

export 'android.dart' show ElAndroidRefresher;
export 'ios.dart' show ElIosRefresher;

/// 为启用下拉刷新且未指定刷新器的列表提供默认配置。
///
/// [context] 位于当前列表的滚动视口内，可读取局部主题和滚动环境。
typedef ElRefresherBuilder = ElRefresher Function(BuildContext context);
