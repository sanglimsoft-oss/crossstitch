import 'dart:convert';
import 'dart:typed_data';

import 'cells.dart';
import 'json.dart';

/// An immutable bitmap of finished stitches.
final class DoneGrid {
  DoneGrid._(this.columns, this.rows, this._bits, this.doneCount);

  /// Creates a chart with nothing stitched.
  factory DoneGrid(int columns, int rows) {
    RangeError.checkValueInInterval(columns, 1, maxSide, 'columns');
    RangeError.checkValueInInterval(rows, 1, maxSide, 'rows');
    return DoneGrid._(columns, rows, Uint8List(columns * rows), 0);
  }

  /// Reads the output of [toJson].
  factory DoneGrid.fromJson(Object? source) {
    final json = asObject(source, 'grid');
    checkVersion(json);
    final columns = asInt(json['columns'], 'columns', min: 1, max: maxSide);
    final rows = asInt(json['rows'], 'rows', min: 1, max: maxSide);
    final Uint8List bytes;
    try {
      bytes = base64.decode(asString(json['data'], 'data'));
    } on FormatException {
      throw const FormatException('data is not valid base64');
    }
    final bits = Uint8List(columns * rows);
    var position = 0, value = 0, done = 0, run = 0, shift = 0;
    var first = true;
    for (final byte in bytes) {
      run |= (byte & 0x7f) << shift;
      if (byte & 0x80 != 0) {
        shift += 7;
        if (shift > 28) throw const FormatException('Run length is too long');
        continue;
      }
      // Only the leading run may be empty (a chart starting with a done cell).
      if ((run == 0 && !first) || run > bits.length - position) {
        throw const FormatException('Invalid run length');
      }
      if (value == 1) {
        bits.fillRange(position, position + run, 1);
        done += run;
      }
      position += run;
      value ^= 1;
      run = 0;
      shift = 0;
      first = false;
    }
    if (shift != 0 || position != bits.length) {
      throw const FormatException('data does not cover the chart');
    }
    return DoneGrid._(columns, rows, bits, done);
  }

  /// Largest accepted number of columns or rows.
  static const maxSide = 2000;

  /// Chart width in stitches.
  final int columns;

  /// Chart height in stitches.
  final int rows;

  /// Number of finished stitches.
  final int doneCount;

  final Uint8List _bits;

  /// Number of stitches in the chart.
  int get total => columns * rows;

  /// Whether [cell] lies on the chart.
  bool contains(CellPos cell) =>
      cell.column >= 0 &&
      cell.row >= 0 &&
      cell.column < columns &&
      cell.row < rows;

  /// Whether [cell] is finished; cells outside the chart are not.
  bool isDone(CellPos cell) =>
      contains(cell) && _bits[cell.row * columns + cell.column] == 1;

  /// Returns a copy with [cells] marked [done]; outside cells are ignored.
  DoneGrid mark(Iterable<CellPos> cells, {bool done = true}) {
    final value = done ? 1 : 0;
    return _edit([
      for (final cell in cells)
        if (contains(cell) && _bits[cell.row * columns + cell.column] != value)
          cell.row * columns + cell.column,
    ]);
  }

  /// Returns a copy with the state of one cell flipped.
  DoneGrid toggle(CellPos cell) => mark([cell], done: !isDone(cell));

  /// Row-major indexes whose state differs from [other] of the same size.
  List<int> changedFrom(DoneGrid other) {
    if (other.columns != columns || other.rows != rows) {
      throw ArgumentError('Charts have different sizes');
    }
    return [
      for (var i = 0; i < _bits.length; i++)
        if (_bits[i] != other._bits[i]) i,
    ];
  }

  /// Returns a copy with the cells at the row-major [indexes] flipped.
  DoneGrid flip(Iterable<int> indexes) => _edit(indexes);

  DoneGrid _edit(Iterable<int> indexes) {
    // Nothing to change: keep the instance so that nothing is redrawn.
    if (indexes.isEmpty) return this;
    final bits = Uint8List.fromList(_bits);
    var done = doneCount;
    // Callers may repeat an index, so count from the bit actually changed.
    for (final index in indexes.toSet()) {
      bits[index] ^= 1;
      done += bits[index] == 1 ? 1 : -1;
    }
    return DoneGrid._(columns, rows, bits, done);
  }

  /// JSON form; `data` is base64 of varint run lengths, starting with not done.
  Map<String, Object?> toJson() {
    final bytes = <int>[];
    void write(int run) {
      var rest = run;
      while (rest >= 0x80) {
        bytes.add(rest & 0x7f | 0x80);
        rest >>= 7;
      }
      bytes.add(rest);
    }

    var value = 0, run = 0;
    for (final bit in _bits) {
      if (bit == value) {
        run++;
      } else {
        write(run);
        value = bit;
        run = 1;
      }
    }
    write(run);
    return {
      'version': 1,
      'columns': columns,
      'rows': rows,
      'data': base64.encode(bytes),
    };
  }
}
