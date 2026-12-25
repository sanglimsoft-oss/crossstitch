import 'dart:convert';

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:test/test.dart';

void main() {
  Matcher near(double x, double y) => isA<Point2>()
      .having((p) => p.x, 'x', closeTo(x, 1e-6))
      .having((p) => p.y, 'y', closeTo(y, 1e-6));

  test('rectangle maps linearly', () {
    final grid = GridCalibration(
      topLeft: const Point2(10, 20),
      topRight: const Point2(110, 20),
      bottomRight: const Point2(110, 70),
      bottomLeft: const Point2(10, 70),
      columns: 10,
      rows: 5,
    );
    expect(grid.cellCenter(const CellPos(0, 0)), near(15, 25));
    expect(grid.cellAt(const Point2(109, 69)), const CellPos(9, 4));
    expect(grid.cellAt(const Point2(111, 30)), isNull);
    expect(grid.cellAt(const Point2(9, 30)), isNull);
  });

  test('trapezoid keeps perspective', () {
    final grid = GridCalibration(
      topLeft: const Point2(25, 0),
      topRight: const Point2(75, 0),
      bottomRight: const Point2(100, 100),
      bottomLeft: const Point2(0, 100),
      columns: 2,
      rows: 2,
    );
    // The diagonals cross at (50, 100 / 3), the image of the grid center.
    expect(grid.gridToImage(1, 1), near(50, 100 / 3));
    expect(grid.imageToGrid(const Point2(50, 100 / 3)), near(1, 1));
    expect(grid.cellAt(const Point2(30, 50)), const CellPos(0, 1));
    expect(grid.cellOutline(const CellPos(0, 0)).first, near(25, 0));
    // The side edges meet at y = -100, so points above that are not on the plane.
    expect(grid.imageToGrid(const Point2(50, -150)), isNull);
  });

  test('view transform', () {
    final view = ViewTransform(scale: 2, offset: const Point2(10, 0));
    expect(view.toScreen(const Point2(5, 5)), near(20, 10));
    expect(view.toImage(const Point2(20, 10)), near(5, 5));
    final zoomed = view.zoomAt(const Point2(20, 10), 3);
    expect(zoomed.scale, 6);
    expect(zoomed.toScreen(const Point2(5, 5)), near(20, 10));
    expect(view.zoomAt(const Point2(0, 0), 1000).scale, 50);
    expect(view.pan(1, 2).offset, const Point2(11, 2));
    expect(() => ViewTransform(scale: 0), throwsArgumentError);
    final grid = GridCalibration(
      topLeft: const Point2(0, 0),
      topRight: const Point2(10, 0),
      bottomRight: const Point2(10, 10),
      bottomLeft: const Point2(0, 10),
      columns: 10,
      rows: 10,
    );
    expect(grid.cellAtScreen(const Point2(21, 11), view), const CellPos(5, 5));
  });

  test('bad corners and JSON', () {
    GridCalibration make(List<Point2> p) => GridCalibration(
          topLeft: p[0],
          topRight: p[1],
          bottomRight: p[2],
          bottomLeft: p[3],
          columns: 4,
          rows: 4,
        );
    const square = [Point2(0, 0), Point2(8, 0), Point2(8, 8), Point2(0, 8)];
    // Crossed, collinear and repeated corners.
    expect(() => make([square[0], square[2], square[1], square[3]]),
        throwsArgumentError);
    expect(
        () => make(const [
              Point2(0, 0),
              Point2(1, 1),
              Point2(2, 2),
              Point2(0, 8),
            ]),
        throwsArgumentError);
    expect(() => make([square[0], square[0], square[2], square[3]]),
        throwsArgumentError);
    final json = make(square).toJson();
    expect(
        GridCalibration.fromJson(jsonDecode(jsonEncode(json))).toJson(), json);
    for (final broken in <Map<String, Object?>>[
      {...json, 'corners': <Object?>[]},
      {...json, 'columns': 0},
      {
        ...json,
        'corners': [for (var i = 0; i < 4; i++) const Point2(1, 1).toJson()],
      },
    ]) {
      expect(() => GridCalibration.fromJson(broken), throwsFormatException);
    }
  });
}
