import 'dart:math' as math;

/// Tiny spreadsheet formula engine.
///
/// Supports numbers, cell references (A1), ranges (A1:B5) inside
/// functions, + - * / ^ %, parentheses, unary minus and the functions
/// SUM, AVG/AVERAGE, MIN, MAX, COUNT, ROUND, ABS, SQRT, IF (with
/// comparison operators > < >= <= = <>).
class FormulaEngine {
  FormulaEngine(this.raw);

  /// Raw cell contents keyed like "A1".
  final Map<String, String> raw;

  final Map<String, Object> _cache = {};
  final Set<String> _visiting = {};

  static String colName(int index) {
    var n = index + 1;
    var s = '';
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(65 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }

  static int colIndex(String letters) {
    var n = 0;
    for (final c in letters.toUpperCase().codeUnits) {
      n = n * 26 + (c - 64);
    }
    return n - 1;
  }

  static String key(int row, int col) => '${colName(col)}${row + 1}';

  /// Splits "B12" into (row 11, col 1).
  static (int, int)? parseRef(String ref) {
    final m = RegExp(r'^([A-Za-z]+)(\d+)$').firstMatch(ref.trim());
    if (m == null) return null;
    return (int.parse(m.group(2)!) - 1, colIndex(m.group(1)!));
  }

  /// Displayed value of a cell: formula result, number or text.
  String display(String cellKey) {
    final v = value(cellKey);
    if (v is double) return formatNumber(v);
    return '$v';
  }

  static String formatNumber(double v) {
    if (v.isNaN || v.isInfinite) return '#NUM!';
    if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
    var s = v.toStringAsFixed(6);
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return s;
  }

  /// Value of a cell: double for numbers, String for text/errors.
  Object value(String cellKey) {
    final k = cellKey.toUpperCase();
    if (_cache.containsKey(k)) return _cache[k]!;
    final text = raw[k]?.trim() ?? '';
    Object result;
    if (text.startsWith('=')) {
      if (_visiting.contains(k)) return '#CYCLE!';
      _visiting.add(k);
      try {
        result = _Parser(text.substring(1), this).parse();
      } on FormulaError catch (e) {
        result = e.code;
      } catch (_) {
        result = '#ERROR!';
      }
      _visiting.remove(k);
    } else {
      result = double.tryParse(text.replaceAll(',', '')) ?? text;
    }
    _cache[k] = result;
    return result;
  }

  double numberAt(String cellKey) {
    final v = value(cellKey);
    if (v is double) return v;
    if (v is String && v.startsWith('#')) throw FormulaError(v);
    return 0;
  }

  /// Numeric values in a range (text cells skipped).
  List<double> range(String a, String b) {
    final s = parseRef(a), e = parseRef(b);
    if (s == null || e == null) throw FormulaError('#REF!');
    final out = <double>[];
    for (var r = math.min(s.$1, e.$1); r <= math.max(s.$1, e.$1); r++) {
      for (var c = math.min(s.$2, e.$2); c <= math.max(s.$2, e.$2); c++) {
        final v = value(key(r, c));
        if (v is double) out.add(v);
        if (v is String && v.startsWith('#')) throw FormulaError(v);
      }
    }
    return out;
  }
}

class FormulaError implements Exception {
  FormulaError(this.code);
  final String code;
}

class _Parser {
  _Parser(String src, this.engine) : s = src.replaceAll(' ', '');
  final String s;
  final FormulaEngine engine;
  int i = 0;

  double parse() {
    final v = _comparison();
    if (i != s.length) throw FormulaError('#ERROR!');
    return v;
  }

  bool _eat(String t) {
    if (s.startsWith(t, i)) {
      i += t.length;
      return true;
    }
    return false;
  }

  double _comparison() {
    var l = _expr();
    for (final op in ['>=', '<=', '<>', '>', '<', '=']) {
      if (_eat(op)) {
        final r = _expr();
        final res = switch (op) {
          '>=' => l >= r,
          '<=' => l <= r,
          '<>' => l != r,
          '>' => l > r,
          '<' => l < r,
          _ => l == r,
        };
        l = res ? 1 : 0;
        break;
      }
    }
    return l;
  }

  double _expr() {
    var v = _term();
    while (i < s.length) {
      if (_eat('+')) {
        v += _term();
      } else if (_eat('-')) {
        v -= _term();
      } else {
        break;
      }
    }
    return v;
  }

  double _term() {
    var v = _power();
    while (i < s.length) {
      if (_eat('*')) {
        v *= _power();
      } else if (_eat('/')) {
        final d = _power();
        if (d == 0) throw FormulaError('#DIV/0!');
        v /= d;
      } else {
        break;
      }
    }
    return v;
  }

  double _power() {
    var v = _unary();
    if (_eat('^')) v = math.pow(v, _power()).toDouble();
    return v;
  }

  double _unary() {
    if (_eat('-')) return -_unary();
    if (_eat('+')) return _unary();
    var v = _primary();
    if (_eat('%')) v /= 100;
    return v;
  }

  double _primary() {
    if (_eat('(')) {
      final v = _comparison();
      if (!_eat(')')) throw FormulaError('#ERROR!');
      return v;
    }
    final num = RegExp(r'\d+(\.\d+)?|\.\d+').matchAsPrefix(s, i);
    if (num != null) {
      i = num.end;
      return double.parse(num.group(0)!);
    }
    final word = RegExp(r'[A-Za-z]+\d*').matchAsPrefix(s, i);
    if (word == null) throw FormulaError('#ERROR!');
    final w = word.group(0)!;
    i = word.end;
    if (RegExp(r'^[A-Za-z]+\d+$').hasMatch(w) && !s.startsWith('(', i)) {
      return engine.numberAt(w.toUpperCase());
    }
    if (!_eat('(')) throw FormulaError('#NAME?');
    final args = _args();
    return _call(w.toUpperCase(), args);
  }

  List<double> _args() {
    final out = <double>[];
    if (_eat(')')) return out;
    while (true) {
      final range = RegExp(r'([A-Za-z]+\d+):([A-Za-z]+\d+)').matchAsPrefix(s, i);
      if (range != null) {
        i = range.end;
        out.addAll(engine.range(range.group(1)!, range.group(2)!));
      } else {
        out.add(_comparison());
      }
      if (_eat(')')) return out;
      if (!_eat(',') && !_eat(';')) throw FormulaError('#ERROR!');
    }
  }

  double _call(String f, List<double> a) {
    switch (f) {
      case 'SUM':
        return a.fold(0.0, (s, v) => s + v);
      case 'AVG':
      case 'AVERAGE':
        if (a.isEmpty) throw FormulaError('#DIV/0!');
        return a.fold(0.0, (s, v) => s + v) / a.length;
      case 'MIN':
        return a.isEmpty ? 0 : a.reduce(math.min);
      case 'MAX':
        return a.isEmpty ? 0 : a.reduce(math.max);
      case 'COUNT':
        return a.length.toDouble();
      case 'ABS':
        return a.first.abs();
      case 'SQRT':
        return math.sqrt(a.first);
      case 'ROUND':
        final p = a.length > 1 ? a[1].toInt() : 0;
        final m = math.pow(10, p);
        return (a.first * m).roundToDouble() / m;
      case 'IF':
        if (a.length < 2) throw FormulaError('#ERROR!');
        return a[0] != 0 ? a[1] : (a.length > 2 ? a[2] : 0);
      default:
        throw FormulaError('#NAME?');
    }
  }
}
