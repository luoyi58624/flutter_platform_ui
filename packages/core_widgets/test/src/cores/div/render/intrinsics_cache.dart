import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/div_test_api.dart';

class _IntrinsicDiv extends RenderDiv {
  _IntrinsicDiv() : super.resolved(.initial);

  final calls = List<int>.filled(4, 0);

  @override
  double computeMinIntrinsicWidth(double height) {
    calls[0]++;
    return super.computeMinIntrinsicWidth(height);
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    calls[1]++;
    return super.computeMaxIntrinsicWidth(height);
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    calls[2]++;
    return super.computeMinIntrinsicHeight(width);
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    calls[3]++;
    return super.computeMaxIntrinsicHeight(width);
  }
}

class _IntrinsicContent extends RenderBox {
  final calls = List<int>.filled(4, 0);
  double extent = 10;

  @override
  double computeMinIntrinsicWidth(double height) {
    calls[0]++;
    return extent;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    calls[1]++;
    return extent * 2;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    calls[2]++;
    return extent + width;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    calls[3]++;
    return extent * 2 + width;
  }
}

void main() {
  test('四种查询复用框架缓存，交错输入也各自保留结果', () {
    final renderDiv = _IntrinsicDiv();
    final child = _IntrinsicContent();
    renderDiv.add(child);
    addTearDown(() {
      renderDiv.remove(child);
      child.dispose();
      renderDiv.dispose();
    });
    final queries = [
      renderDiv.getMinIntrinsicWidth,
      renderDiv.getMaxIntrinsicWidth,
      renderDiv.getMinIntrinsicHeight,
      renderDiv.getMaxIntrinsicHeight,
    ];
    for (final (index, query) in queries.indexed) {
      final first = query(30);
      query(60);
      expect(query(30), first);
      expect(renderDiv.calls[index], 2);
    }
    expect(child.calls, [1, 1, 2, 2]);
    expect(renderDiv.hasSize, isFalse);
    expect(child.hasSize, isFalse);
  });

  test('子节点标脏同时清理框架缓存并通知宿主', () {
    final renderDiv = _IntrinsicDiv();
    final child = _IntrinsicContent();
    renderDiv.add(child);
    addTearDown(() {
      renderDiv.remove(child);
      child.dispose();
      renderDiv.dispose();
    });
    expect(renderDiv.getMinIntrinsicWidth(30), 10);
    expect(renderDiv.getMaxIntrinsicWidth(30), 20);
    expect(renderDiv.getMinIntrinsicHeight(30), 40);
    expect(renderDiv.getMaxIntrinsicHeight(30), 50);
    child.extent = 25;
    child.markNeedsLayout();
    expect(renderDiv.getMinIntrinsicWidth(30), 25);
    expect(renderDiv.getMaxIntrinsicWidth(30), 50);
    expect(renderDiv.getMinIntrinsicHeight(30), 55);
    expect(renderDiv.getMaxIntrinsicHeight(30), 80);
    expect(renderDiv.calls, [2, 2, 2, 2]);
    expect(child.calls, [2, 2, 2, 2]);
    expect(renderDiv.hasSize, isFalse);
    expect(child.hasSize, isFalse);
  });
}
