import 'dart:math' as math;

import 'package:flutter/foundation.dart';

typedef Calculation = ({String expression, double answer});
typedef _Number = ({double value, String label});

/// 标准模式在下一次运算符时立即结算；科学模式在括号或等号处按优先级结算。
/// 尚未提交的输入保留小数点和末尾的零，内部结果不会从带千分位的显示文本反解析。
class DeskCalculator extends ChangeNotifier {
  bool scientific = false;
  bool exponential = false;
  String angle = 'DEG';
  final history = <Calculation>[];
  final memory = <double>[];
  final _levels = [_Level()];
  _Level get _line => _levels.last;
  double _value = 0;
  String? _digits;
  String? _formula;
  String? _error;
  String? _result;
  (String, _Number)? _repeat;
  bool _waiting = false;

  double get value => _value;
  String? get error => _error;
  bool get typing => _digits != null;
  int get depth => _levels.length - 1;
  String get expression {
    if (_result != null) return _result!;
    final prefix = _levels.map((level) => level.prefix).join('(');
    return '$prefix${_waiting ? '' : _formula ?? ''}'.trimRight();
  }

  String get display => _error ?? _digits ?? format(_value, exponential: exponential);
  _Number get _current => (value: _value, label: _formula ?? format(_value));

  static String format(double n, {bool exponential = false}) {
    if (n == 0) return '0';
    final text = exponential || n.abs() >= 1e16 || n.abs() < 1e-10
        ? n.toStringAsExponential(14)
        : n.toStringAsPrecision(15);
    final parts = text.split('e');
    var mantissa = parts.first;
    if (mantissa.contains('.')) mantissa = mantissa.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return parts.length == 1 ? mantissa : '${mantissa}e${parts[1]}';
  }

  /// 保留键入中的小数尾零、负号与指数部分。
  static String grouped(String raw) {
    final match = RegExp(r'^(-?)(\d+)(.*)$').firstMatch(raw);
    if (match == null) return raw;
    final digits = match[2]!;
    final out = StringBuffer(match[1]!);
    for (int i = 0; i < digits.length; i++) {
      if (i != 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    out.write(match[3]);
    return out.toString();
  }

  void _reset() {
    _levels
      ..clear()
      ..add(_Level());
    _digits = _formula = _result = _error = null;
    _repeat = null;
    _value = 0;
    _waiting = false;
  }

  /// 记忆与历史跨模式保留。切换不会把半个表达式当作另一个模式的输入。
  void switchMode(bool enabled) {
    if (scientific == enabled) return;
    scientific = enabled;
    exponential = false;
    _reset();
    notifyListeners();
  }

  void _write(double number, {String? formula, String? digits}) {
    if (number.isNaN) throw const _Invalid('输入无效');
    if (!number.isFinite) throw const _Invalid('溢出');
    _value = number;
    _formula = formula;
    _digits = digits;
    _result = null;
    _waiting = false;
  }

  void _input(String key) {
    if (_result != null || _error != null) _reset();
    var raw = _digits ?? (key == 'exp' ? format(_value) : '0');
    if (key == '±') {
      if (raw.contains('e')) {
        raw = raw.contains('e-') ? raw.replaceFirst('e-', 'e+') : raw.replaceFirst('e+', 'e-');
      } else {
        raw = raw.startsWith('-') ? raw.substring(1) : '-$raw';
      }
    } else if (key == 'exp') {
      if (raw.contains('e')) return;
      raw = '${raw}e+0';
    } else if (key == '.') {
      if (raw.contains('.') || raw.contains('e')) return;
      raw += '.';
    } else if (key == '⌫') {
      if (_digits == null) return;
      if (raw.endsWith('e+0') || raw.endsWith('e-0')) {
        raw = raw.substring(0, raw.length - 3);
      } else {
        raw = raw.substring(0, raw.length - 1);
        if (raw.endsWith('e+') || raw.endsWith('e-')) raw += '0';
        if (raw.isEmpty || raw == '-') raw = '0';
      }
    } else if (raw.contains('e')) {
      final i = raw.indexOf('e') + 2;
      if (raw.length - i >= 3) return;
      raw = raw.substring(0, i) + (raw.substring(i) == '0' ? '' : raw.substring(i)) + key;
    } else {
      if (raw.replaceAll(RegExp(r'[-.]'), '').length >= 16) return;
      raw =
          (raw == '0'
              ? ''
              : raw == '-0'
              ? '-'
              : raw) +
          key;
    }
    _write(double.parse(raw), digits: raw);
  }

  void _operator(String op) {
    if (_waiting && _line.ops.isNotEmpty) {
      _line.ops.last = op;
      return;
    }
    if (!scientific && _line.ops.isNotEmpty) {
      _write(_line.evaluate(_current));
      _line.clear();
    }
    _line.values.add(_current);
    _line.ops.add(op);
    _digits = _formula = _result = null;
    _repeat = null;
    _waiting = true;
  }

  void _open() {
    if (depth >= 64) throw const _Invalid('括号过多');
    if (_result != null) _reset();
    if (!_waiting && (_digits != null || _formula != null)) _operator('×');
    _levels.add(_Level());
    _write(0);
    _waiting = true;
  }

  void _close() {
    if (depth == 0) return;
    final before = _current;
    final line = _levels.removeLast();
    _write(line.evaluate(before), formula: '(${line.prefix}${before.label})');
  }

  void _equals() {
    while (depth > 0) {
      _close();
    }
    if (_result != null && _repeat != null) {
      final (op, right) = _repeat!;
      _line.values.add((value: _value, label: format(_value)));
      _line.ops.add(op);
      _write(right.value, formula: right.label);
    }
    final last = _current;
    if (_line.ops.isEmpty && _formula == null) return;
    final expr = '${_line.prefix}${last.label} =';
    _repeat = _line.ops.isEmpty ? null : (_line.ops.last, last);
    _write(_line.evaluate(last));
    _line.clear();
    _result = expr;
    history.insert(0, (expression: expr, answer: _value));
    if (history.length > 100) history.removeLast();
  }

  double _angleFactor() => angle == 'DEG'
      ? math.pi / 180
      : angle == 'GRAD'
      ? math.pi / 200
      : 1;
  double _roundedTrig(double n) => n.abs() < 1e-15 ? 0 : n;
  static double _factorial(double n) {
    if (n < 0 || n != n.floorToDouble()) throw const _Invalid('输入无效');
    if (n > 170) throw const _Invalid('溢出');
    double answer = 1;
    for (int i = 2; i <= n; i++) {
      answer *= i;
    }
    return answer;
  }

  void _function(String key) {
    final n = _value;
    final label = _current.label;
    final r = n * _angleFactor();
    final result = switch (key) {
      '1/x' => _Level.apply(1, '÷', n),
      'x²' => n * n,
      'x³' => n * n * n,
      '√x' => math.sqrt(n),
      '∛x' => n.sign * math.pow(n.abs(), 1 / 3).toDouble(),
      '|x|' => n.abs(),
      'n!' => _factorial(n),
      '±' => -n,
      '10ˣ' => math.pow(10, n).toDouble(),
      '2ˣ' => math.pow(2, n).toDouble(),
      'eˣ' => math.exp(n),
      'log' => math.log(n) / math.ln10,
      'ln' => math.log(n),
      'sin' => _roundedTrig(math.sin(r)),
      'cos' => _roundedTrig(math.cos(r)),
      'tan' => math.cos(r).abs() < 1e-15 ? throw const _Invalid('输入无效') : _roundedTrig(math.tan(r)),
      'sin⁻¹' => math.asin(n) / _angleFactor(),
      'cos⁻¹' => math.acos(n) / _angleFactor(),
      'tan⁻¹' => math.atan(n) / _angleFactor(),
      'floor' => n.floorToDouble(),
      'ceil' => n.ceilToDouble(),
      'round' => n.roundToDouble(),
      '%' =>
        (_line.ops.isNotEmpty && const {'+', '−'}.contains(_line.ops.last) ? _line.values.last.value : 1) * n / 100,
      _ => throw ArgumentError.value(key, 'key'),
    };
    _write(
      result,
      formula: switch (key) {
        'x²' => 'sqr($label)',
        'x³' => 'cube($label)',
        '√x' => '√($label)',
        '∛x' => '∛($label)',
        '1/x' => '1/($label)',
        '±' => 'negate($label)',
        '%' => format(result),
        _ => '$key($label)',
      },
    );
  }

  /// 读取历史不污染记忆；召回记忆时若正等待右操作数则保留当前算式。
  void recall(Calculation item) {
    _reset();
    _write(item.answer);
    _result = item.expression;
    notifyListeners();
  }

  void clearHistory() {
    history.clear();
    notifyListeners();
  }

  /// 只接受完整、有限的十进制数，不解释公式或执行任何表达式。
  bool paste(String raw) {
    final number = raw.trim().replaceAll('−', '-');
    if (!RegExp(r'^[+-]?(?:(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?$').hasMatch(number)) {
      return false;
    }
    final n = double.tryParse(number.replaceAll(',', ''));
    if (n == null || !n.isFinite) return false;
    if (_result != null || _error != null) _reset();
    _write(n);
    notifyListeners();
    return true;
  }

  void press(String key, {int index = 0}) {
    final digit = key.length == 1 && key.codeUnitAt(0) >= 48 && key.codeUnitAt(0) <= 57;
    if (_error != null && !digit && !const {'.', 'C', 'CE', '⌫', 'MC', 'MR'}.contains(key)) return;
    try {
      if (digit || key == '.' || key == 'exp' || key == '±' && typing) {
        _input(key);
      } else if (_Level.rank.containsKey(key)) {
        _operator(key);
      } else {
        switch (key) {
          case 'C':
            _reset();
          case 'CE':
            if (_error != null || _result != null) {
              _reset();
            } else {
              _write(0);
            }
          case '⌫':
            if (_error != null) {
              _reset();
            } else if (typing) {
              _input(key);
            }
          case '(':
            _open();
          case ')':
            _close();
          case '=':
            _equals();
          case 'π' || 'e':
            if (_result != null) _reset();
            _write(key == 'π' ? math.pi : math.e, formula: key);
          case 'F-E':
            exponential = !exponential;
            _digits = null;
          case 'DEG' || 'RAD' || 'GRAD':
            angle = switch (angle) {
              'DEG' => 'RAD',
              'RAD' => 'GRAD',
              _ => 'DEG',
            };
          case 'MC':
            memory.clear();
          case 'MS':
            memory.insert(0, _value);
            if (memory.length > 100) memory.removeLast();
            _digits = null;
          case 'MR':
            if (index >= 0 && index < memory.length) {
              if (_result != null || _error != null) _reset();
              _write(memory[index]);
            }
          case 'remove':
            if (index >= 0 && index < memory.length) memory.removeAt(index);
          case 'M+' || 'M−':
            if (memory.isEmpty) memory.add(0);
            if (index < 0 || index >= memory.length) return;
            final next = memory[index] + (key == 'M+' ? _value : -_value);
            if (!next.isFinite) throw const _Invalid('溢出');
            memory[index] = next;
            _digits = null;
          default:
            _function(key);
        }
      }
    } on _Invalid catch (problem) {
      _error = problem.message;
    }
    notifyListeners();
  }
}

class const _Invalid(final String message) implements Exception;

/// 每层括号内独立的操作数与操作符。乘方右结合，其余同优先级的运算左结合。
class _Level {
  static const rank = {'+': 1, '−': 1, '×': 2, '÷': 2, 'mod': 2, 'xʸ': 3, 'ʸ√x': 3, 'logᵧ': 3};
  final values = <_Number>[];
  final ops = <String>[];
  String get prefix => [for (int i = 0; i < ops.length; i++) '${values[i].label} ${ops[i]} '].join();
  void clear() {
    values.clear();
    ops.clear();
  }

  static double apply(double a, String op, double b) {
    if ((op == '÷' || op == 'mod') && b == 0) throw _Invalid(a == 0 ? '结果未定义' : '除数不能为零');
    final result = switch (op) {
      '+' => a + b,
      '−' => a - b,
      '×' => a * b,
      '÷' => a / b,
      'mod' => a.remainder(b),
      'xʸ' => math.pow(a, b).toDouble(),
      'ʸ√x' =>
        b == 0
            ? double.nan
            : a < 0 && b.abs() % 2 == 1
            ? -math.pow(-a, 1 / b).toDouble()
            : math.pow(a, 1 / b).toDouble(),
      'logᵧ' => a <= 0 || b <= 0 || b == 1 ? double.nan : math.log(a) / math.log(b),
      _ => throw ArgumentError.value(op, 'op'),
    };
    if (result.isNaN) throw const _Invalid('输入无效');
    if (!result.isFinite) throw const _Invalid('溢出');
    return result;
  }

  double evaluate(_Number end) {
    final numbers = <double>[];
    final pending = <String>[];
    void reduce() {
      final b = numbers.removeLast(), a = numbers.removeLast();
      numbers.add(apply(a, pending.removeLast(), b));
    }

    for (int i = 0; i < ops.length; i++) {
      final op = ops[i];
      numbers.add(values[i].value);
      while (pending.isNotEmpty) {
        final previous = rank[pending.last]!, current = rank[op]!;
        if (previous < current || previous == current && op == 'xʸ') break;
        reduce();
      }
      pending.add(op);
    }
    numbers.add(end.value);
    while (pending.isNotEmpty) {
      reduce();
    }
    return numbers.single;
  }
}
