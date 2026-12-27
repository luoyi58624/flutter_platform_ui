import 'package:flutter_test/flutter_test.dart';

import 'workload.dart';

void main() {
  test('漏发 Update、重复点击和遗漏 Cancel 均不能进入性能统计', () {
    final missingMove = EventCalls()
      ..starts = 1
      ..updates = EventTrace.moves - 1
      ..dx = EventTrace.moves * 2.0
      ..ends = 1;
    expect(() => missingMove.verifyAndReset(.horizontal, true, null), throwsStateError);
    final extraTap = EventCalls()
      ..tap()
      ..tap();
    expect(() => extraTap.verifyAndReset(.tap, false, null), throwsStateError);
    final missingCancel = EventCalls()
      ..starts = 1
      ..updates = EventTrace.moves
      ..dy = EventTrace.moves * 2.0;
    expect(() => missingCancel.verifyAndReset(.verticalCancel, true, null), throwsStateError);
  });

  test('次数正确但位移、角度或平台应答不匹配同样拒绝', () {
    final calls = EventCalls()
      ..starts = 1
      ..updates = EventTrace.moves
      ..ends = 1;
    expect(() => calls.verifyAndReset(.vertical, true, null), throwsStateError);
    calls
      ..scale = 1
      ..angle = double.nan
      ..angleSum = EventTrace.turn * (EventTrace.moves + 1) / 2;
    expect(() => calls.verifyAndReset(.rotation, true, null), throwsStateError);
    final wheel = EventCalls()
      ..updates = EventTrace.moves
      ..dy = EventTrace.moves * 20.0
      ..replies = EventTrace.moves - 1;
    expect(() => wheel.verifyAndReset(.wheel, false, null), throwsStateError);
  });

  test('嵌套点击不能送到祖先，移出取消必须先有按下', () {
    final leaked = EventCalls()
      ..tap()
      ..other();
    expect(() => leaked.verifyAndReset(.tap10, true, null), throwsStateError);
    final outOfOrder = EventCalls();
    expect(outOfOrder.cancelTap, throwsStateError);
    outOfOrder.starts = 1;
    outOfOrder.cancelTap();
    expect(outOfOrder.cancelTap, throwsStateError);
  });

  test('双指焦点逐笔检查；已消费滚轮不能请求平台继续滚动', () {
    final calls = EventCalls();
    expect(() => calls.translate(const Offset(2, 0)), throwsStateError);
    calls
      ..updates = EventTrace.moves
      ..dy = EventTrace.moves * 20.0
      ..replies = EventTrace.moves;
    expect(() => calls.verifyAndReset(.wheelConsumed, false, null), throwsStateError);
    calls.replies = -EventTrace.moves;
    calls.verifyAndReset(.wheelConsumed, false, null);
  });
}
