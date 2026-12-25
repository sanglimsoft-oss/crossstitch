import 'dart:math' as math;

import 'cells.dart';
import 'done_grid.dart';
import 'json.dart';

/// A point in image or screen coordinates.
final class Point2 {
  /// Creates a point.
  const Point2(this.x, this.y);

  /// Reads the output of [toJson].
  factory Point2.fromJson(Object? source) {
    final json = asObject(source, 'point');
    return Point2(asNumber(json['x'], 'x'), asNumber(json['y'], 'y'));
  }

  /// Horizontal position.
  final double x;

  /// Vertical position.
  final double y;

  /// JSON form.
  Map<String, Object?> toJson() => {'x': x, 'y': y};

  @override
  bool operator ==(Object other) =>
      other is Point2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// Zoom and pan of the image on screen: `screen = image * scale + offset`.
final class ViewTransform {
  /// Creates a transform; [scale] must be positive.
  ViewTransform({this.scale = 1, this.offset = const Point2(0, 0)}) {
    if (!(scale > 0 && scale.isFinite)) {
      throw ArgumentError.value(scale, 'scale', 'must be positive');
    }
  }

  /// Screen pixels per image pixel.
  final double scale;

  /// Screen position of the image origin.
  final Point2 offset;

  /// Converts an image point to the screen.
  Point2 toScreen(Point2 image) =>
      Point2(image.x * scale + offset.x, image.y * scale + offset.y);

  /// Converts a screen point to the image.
  Point2 toImage(Point2 screen) =>
      Point2((screen.x - offset.x) / scale, (screen.y - offset.y) / scale);

  /// Moves the view by screen distances.
  ViewTransform pan(double dx, double dy) =>
      ViewTransform(scale: scale, offset: Point2(offset.x + dx, offset.y + dy));

  /// Multiplies the zoom by [factor], keeping the point under [focal] fixed.
  ///
  /// The resulting scale is clamped to `minScale..maxScale`.
  ViewTransform zoomAt(Point2 focal, double factor,
      {double minScale = 0.05, double maxScale = 50}) {
    final next = (scale * factor).clamp(minScale, maxScale);
    final anchor = toImage(focal);
    return ViewTransform(
      scale: next,
      offset: Point2(focal.x - anchor.x * next, focal.y - anchor.y * next),
    );
  }
}

/// Alignment of a chart grid with a photo or scan of the chart.
///
/// Grid coordinates run from `(0, 0)` at the top left corner of the chart to
/// `(columns, rows)` at the bottom right; a perspective transform maps them to
/// image coordinates.
final class GridCalibration {
  /// Creates a calibration from the four chart corners in the image.
  ///
  /// The corners must form a convex quadrilateral.
  GridCalibration({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
    required this.columns,
    required this.rows,
  }) {
    RangeError.checkValueInInterval(columns, 1, DoneGrid.maxSide, 'columns');
    RangeError.checkValueInInterval(rows, 1, DoneGrid.maxSide, 'rows');
    _checkConvex([topLeft, topRight, bottomRight, bottomLeft]);
    _forward = _solve([topLeft, topRight, bottomRight, bottomLeft]);
    _inverse = _adjugate(_forward);
  }

  /// Reads the output of [toJson].
  factory GridCalibration.fromJson(Object? source) {
    final json = asObject(source, 'calibration');
    checkVersion(json);
    final corners = asList(json['corners'], 'corners');
    if (corners.length != 4) {
      throw const FormatException('Exactly 4 corners are required');
    }
    final points = [for (final c in corners) Point2.fromJson(c)];
    final columns =
        asInt(json['columns'], 'columns', min: 1, max: DoneGrid.maxSide);
    final rows = asInt(json['rows'], 'rows', min: 1, max: DoneGrid.maxSide);
    return decoded(() => GridCalibration(
          topLeft: points[0],
          topRight: points[1],
          bottomRight: points[2],
          bottomLeft: points[3],
          columns: columns,
          rows: rows,
        ));
  }

  /// Image position of the chart's top left corner.
  final Point2 topLeft;

  /// Image position of the chart's top right corner.
  final Point2 topRight;

  /// Image position of the chart's bottom right corner.
  final Point2 bottomRight;

  /// Image position of the chart's bottom left corner.
  final Point2 bottomLeft;

  /// Chart width in stitches.
  final int columns;

  /// Chart height in stitches.
  final int rows;

  // Row-major 3x3 matrices between the unit square and the image.
  late final List<double> _forward;
  late final List<double> _inverse;

  /// Returns a copy with the given fields replaced.
  GridCalibration copyWith({
    Point2? topLeft,
    Point2? topRight,
    Point2? bottomRight,
    Point2? bottomLeft,
    int? columns,
    int? rows,
  }) =>
      GridCalibration(
        topLeft: topLeft ?? this.topLeft,
        topRight: topRight ?? this.topRight,
        bottomRight: bottomRight ?? this.bottomRight,
        bottomLeft: bottomLeft ?? this.bottomLeft,
        columns: columns ?? this.columns,
        rows: rows ?? this.rows,
      );

  /// JSON form; corners are listed clockwise from the top left.
  Map<String, Object?> toJson() => {
        'version': 1,
        'corners': [
          topLeft.toJson(),
          topRight.toJson(),
          bottomRight.toJson(),
          bottomLeft.toJson(),
        ],
        'columns': columns,
        'rows': rows,
      };

  /// Image position of a grid coordinate, which may be fractional.
  Point2 gridToImage(double column, double row) {
    final m = _forward;
    final u = column / columns, v = row / rows;
    final w = m[6] * u + m[7] * v + m[8];
    return Point2(
      (m[0] * u + m[1] * v + m[2]) / w,
      (m[3] * u + m[4] * v + m[5]) / w,
    );
  }

  /// Grid coordinate of an image point, or `null` beyond the horizon.
  Point2? imageToGrid(Point2 image) {
    final m = _inverse;
    final w = m[6] * image.x + m[7] * image.y + m[8];
    if (!(w > 0)) return null;
    return Point2(
      (m[0] * image.x + m[1] * image.y + m[2]) / w * columns,
      (m[3] * image.x + m[4] * image.y + m[5]) / w * rows,
    );
  }

  /// Image position of the middle of [cell].
  Point2 cellCenter(CellPos cell) =>
      gridToImage(cell.column + 0.5, cell.row + 0.5);

  /// Image outline of [cell], clockwise from its top left corner.
  List<Point2> cellOutline(CellPos cell) => [
        gridToImage(cell.column.toDouble(), cell.row.toDouble()),
        gridToImage(cell.column + 1, cell.row.toDouble()),
        gridToImage(cell.column + 1, cell.row + 1),
        gridToImage(cell.column.toDouble(), cell.row + 1),
      ];

  /// The cell under an image point, or `null` outside the chart.
  CellPos? cellAt(Point2 image) {
    final grid = imageToGrid(image);
    if (grid == null ||
        !(grid.x >= 0 && grid.y >= 0 && grid.x < columns && grid.y < rows)) {
      return null;
    }
    return CellPos(grid.x.floor(), grid.y.floor());
  }

  /// The cell under a screen point of a zoomed and panned view.
  CellPos? cellAtScreen(Point2 screen, ViewTransform view) =>
      cellAt(view.toImage(screen));
}

void _checkConvex(List<Point2> p) {
  var positive = 0, negative = 0;
  for (var i = 0; i < 4; i++) {
    final a = p[i], b = p[(i + 1) % 4], c = p[(i + 2) % 4];
    final abx = b.x - a.x, aby = b.y - a.y;
    final bcx = c.x - b.x, bcy = c.y - b.y;
    final cross = abx * bcy - aby * bcx;
    // Compare with the edge lengths so that the test ignores image size.
    final tolerance = 1e-6 *
        math.sqrt(abx * abx + aby * aby) *
        math.sqrt(bcx * bcx + bcy * bcy);
    if (cross > tolerance) positive++;
    if (cross < -tolerance) negative++;
  }
  if (positive != 4 && negative != 4) {
    throw ArgumentError('Corners must form a convex quadrilateral');
  }
}

/// Homography taking the unit square corners to [p] (Gaussian elimination).
List<double> _solve(List<Point2> p) {
  const square = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)];
  final a = <List<double>>[];
  for (var i = 0; i < 4; i++) {
    final (u, v) = square[i];
    final x = p[i].x, y = p[i].y;
    a.add([u, v, 1, 0, 0, 0, -u * x, -v * x, x]);
    a.add([0, 0, 0, u, v, 1, -u * y, -v * y, y]);
  }
  for (var col = 0; col < 8; col++) {
    var pivot = col;
    for (var row = col + 1; row < 8; row++) {
      if (a[row][col].abs() > a[pivot][col].abs()) pivot = row;
    }
    final swap = a[col];
    a[col] = a[pivot];
    a[pivot] = swap;
    for (var row = 0; row < 8; row++) {
      if (row == col) continue;
      final factor = a[row][col] / a[col][col];
      for (var k = col; k < 9; k++) {
        a[row][k] -= factor * a[col][k];
      }
    }
  }
  return [for (var i = 0; i < 8; i++) a[i][8] / a[i][i], 1];
}

/// Inverse of a 3x3 matrix, keeping the sign of the homogeneous coordinate.
List<double> _adjugate(List<double> m) {
  final [a, b, c, d, e, f, g, h, i] = m;
  final adj = [
    e * i - f * h,
    c * h - b * i,
    b * f - c * e,
    f * g - d * i,
    a * i - c * g,
    c * d - a * f,
    d * h - e * g,
    b * g - a * h,
    a * e - b * d,
  ];
  final determinant = a * adj[0] + b * adj[3] + c * adj[6];
  return [for (final value in adj) value / determinant];
}
