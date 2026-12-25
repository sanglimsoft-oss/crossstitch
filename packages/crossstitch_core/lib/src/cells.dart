import 'json.dart';

/// A stitch position, counted from the top left of the chart.
final class CellPos {
  /// Creates a position.
  const CellPos(this.column, this.row);

  /// Reads the output of [toJson].
  factory CellPos.fromJson(Object? source) {
    final json = asObject(source, 'cell');
    return CellPos(
      asInt(json['column'], 'column', min: 0, max: 1 << 20),
      asInt(json['row'], 'row', min: 0, max: 1 << 20),
    );
  }

  /// Column index.
  final int column;

  /// Row index.
  final int row;

  /// JSON form.
  Map<String, Object?> toJson() => {'column': column, 'row': row};

  @override
  bool operator ==(Object other) =>
      other is CellPos && other.column == column && other.row == row;

  @override
  int get hashCode => Object.hash(column, row);

  @override
  String toString() => '($column, $row)';
}

/// Cells on the line from [a] to [b], both included (Bresenham).
List<CellPos> cellLine(CellPos a, CellPos b) {
  final dx = (b.column - a.column).abs(), dy = -(b.row - a.row).abs();
  final sx = a.column < b.column ? 1 : -1, sy = a.row < b.row ? 1 : -1;
  var x = a.column, y = a.row, error = dx + dy;
  final cells = <CellPos>[];
  while (true) {
    cells.add(CellPos(x, y));
    if (x == b.column && y == b.row) return cells;
    final twice = 2 * error;
    if (twice >= dy) {
      error += dy;
      x += sx;
    }
    if (twice <= dx) {
      error += dx;
      y += sy;
    }
  }
}

/// Cells touched by a drag, filling the gaps between touch samples.
Set<CellPos> dragCells(List<CellPos> samples) => {
      if (samples.length == 1) samples.single,
      for (var i = 1; i < samples.length; i++)
        ...cellLine(samples[i - 1], samples[i]),
    };

/// All cells of the rectangle spanned by two corners, in any order.
Iterable<CellPos> rectCells(CellPos a, CellPos b) sync* {
  final left = a.column < b.column ? a.column : b.column;
  final right = a.column < b.column ? b.column : a.column;
  final top = a.row < b.row ? a.row : b.row;
  final bottom = a.row < b.row ? b.row : a.row;
  for (var row = top; row <= bottom; row++) {
    for (var column = left; column <= right; column++) {
      yield CellPos(column, row);
    }
  }
}
